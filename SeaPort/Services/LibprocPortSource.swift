import Darwin
import Foundation

/// Enumerates listening TCP sockets in-process via libproc, so a scan tick
/// costs a few syscalls instead of an lsof fork/exec plus text parsing.
/// Like lsof without root, it only sees processes the user may inspect.
public struct LibprocPortSource: PortSource {
    private let fallback: (any PortSource)?

    /// `fallback` is used only when the process table itself can't be read.
    public init(fallback: (any PortSource)? = LsofPortSource()) {
        self.fallback = fallback
    }

    public func snapshot() async throws -> [PortInfo] {
        let pids: [pid_t]
        do {
            pids = try Libproc.allPids()
        } catch {
            guard let fallback else { throw error }
            return try await fallback.snapshot()
        }
        return ListeningSocket.ports(from: try Self.listeningSockets(of: pids), now: Date())
    }

    static func listeningSockets(of pids: [pid_t]) throws -> [ListeningSocket] {
        var descriptors: [proc_fdinfo] = []
        var userNames: [uid_t: String] = [:]
        var sockets: [ListeningSocket] = []

        for pid in pids {
            try Task.checkCancellation()
            guard let count = Libproc.fileDescriptors(of: pid, into: &descriptors) else { continue }
            let endpoints = descriptors[..<count].compactMap { descriptor in
                descriptor.proc_fdtype == UInt32(PROX_FDTYPE_SOCKET)
                    ? listeningEndpoint(pid: pid, fd: descriptor.proc_fd)
                    : nil
            }
            guard !endpoints.isEmpty, let process = Libproc.bsdInfo(pid: pid) else { continue }

            let processName = processName(of: process)
            let uid = process.pbi_uid
            let user = userNames[uid] ?? userName(uid: uid)
            userNames[uid] = user
            sockets += endpoints.map { endpoint in
                ListeningSocket(
                    pid: pid,
                    port: endpoint.port,
                    processName: processName,
                    user: user,
                    protocolKind: endpoint.protocolKind
                )
            }
        }
        return sockets
    }

    /// Maps `insi_vflag`. A wildcard IPv6 listener without IPV6_V6ONLY sets
    /// both flags because it also accepts IPv4 connections.
    static func protocolKind(vflag: UInt8) -> ProtocolKind? {
        let isIPv4 = Int32(vflag) & INI_IPV4 != 0
        let isIPv6 = Int32(vflag) & INI_IPV6 != 0
        switch (isIPv4, isIPv6) {
        case (true, true): return .both
        case (true, false): return .ipv4
        case (false, true): return .ipv6
        case (false, false): return nil
        }
    }

    private static func listeningEndpoint(pid: pid_t, fd: Int32) -> (port: UInt16, protocolKind: ProtocolKind)? {
        guard let info = Libproc.socketInfo(pid: pid, fd: fd),
              info.psi.soi_kind == Int32(SOCKINFO_TCP),
              info.psi.soi_proto.pri_tcp.tcpsi_state == TSI_S_LISTEN
        else { return nil }
        let address = info.psi.soi_proto.pri_tcp.tcpsi_ini
        guard let kind = protocolKind(vflag: address.insi_vflag) else { return nil }
        // insi_lport holds the in_port_t (network byte order) widened to an int.
        return (UInt16(bigEndian: UInt16(truncatingIfNeeded: address.insi_lport)), kind)
    }

    private static func processName(of process: proc_bsdinfo) -> String {
        let name = Libproc.string(fromCString: process.pbi_name)
        return name.isEmpty ? Libproc.string(fromCString: process.pbi_comm) : name
    }

    private static func userName(uid: uid_t) -> String {
        var entry = passwd()
        var match: UnsafeMutablePointer<passwd>?
        var buffer = [CChar](repeating: 0, count: 1024)
        let name = buffer.withUnsafeMutableBufferPointer { storage -> String? in
            guard getpwuid_r(uid, &entry, storage.baseAddress, storage.count, &match) == 0,
                  match != nil,
                  let name = entry.pw_name
            else { return nil }
            return String(cString: name)
        }
        return name ?? String(uid)
    }
}
