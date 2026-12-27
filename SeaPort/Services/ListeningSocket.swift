import Foundation

/// One listening TCP socket as reported by the OS, before per-port merging.
struct ListeningSocket: Equatable, Sendable {
    let pid: Int32
    let port: UInt16
    let processName: String
    let user: String
    let protocolKind: ProtocolKind
}

extension ListeningSocket {
    private struct PortKey: Hashable {
        let pid: Int32
        let port: UInt16
    }

    /// One `PortInfo` per pid+port in first-seen order. A port reported with
    /// different protocol kinds (IPv4 and IPv6 sockets) becomes `.both`.
    static func ports(from sockets: [ListeningSocket], now: Date) -> [PortInfo] {
        var ports: [PortInfo] = []
        var indexByKey: [PortKey: Int] = [:]
        for socket in sockets {
            let key = PortKey(pid: socket.pid, port: socket.port)
            guard let index = indexByKey[key] else {
                indexByKey[key] = ports.count
                ports.append(PortInfo(
                    port: socket.port,
                    pid: socket.pid,
                    processName: socket.processName,
                    user: socket.user,
                    protocolKind: socket.protocolKind,
                    firstSeenAt: now
                ))
                continue
            }
            let existing = ports[index]
            guard existing.protocolKind != socket.protocolKind, existing.protocolKind != .both else { continue }
            ports[index] = PortInfo(
                port: existing.port,
                pid: existing.pid,
                processName: existing.processName,
                user: existing.user,
                protocolKind: .both,
                firstSeenAt: existing.firstSeenAt
            )
        }
        return ports
    }
}
