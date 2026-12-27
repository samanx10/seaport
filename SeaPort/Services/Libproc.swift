import Darwin

/// Thin wrappers over libproc. Lookups return nil when the process is gone
/// or not inspectable (EPERM for other users' processes without root).
enum Libproc {
    struct Failure: Error {
        let code: Int32
    }

    static func allPids() throws -> [pid_t] {
        let bytesNeeded = proc_listpids(UInt32(PROC_ALL_PIDS), 0, nil, 0)
        guard bytesNeeded > 0 else { throw Failure(code: errno) }
        // Headroom for processes spawned between the sizing call and the read.
        let capacity = Int(bytesNeeded) / MemoryLayout<pid_t>.stride + 64
        var pids = [pid_t](repeating: 0, count: capacity)
        let bytesFilled = pids.withUnsafeMutableBytes { buffer in
            proc_listpids(UInt32(PROC_ALL_PIDS), 0, buffer.baseAddress, Int32(buffer.count))
        }
        guard bytesFilled > 0 else { throw Failure(code: errno) }
        return pids.prefix(Int(bytesFilled) / MemoryLayout<pid_t>.stride).filter { $0 > 0 }
    }

    /// Fills `buffer` with the process's descriptors and returns how many were
    /// written. The kernel truncates silently, so a full buffer means "grow and retry".
    static func fileDescriptors(of pid: pid_t, into buffer: inout [proc_fdinfo]) -> Int? {
        if buffer.isEmpty { buffer = [proc_fdinfo](repeating: proc_fdinfo(), count: 64) }
        while true {
            let bytesFilled = buffer.withUnsafeMutableBytes { raw in
                proc_pidinfo(pid, PROC_PIDLISTFDS, 0, raw.baseAddress, Int32(raw.count))
            }
            guard bytesFilled > 0 else { return nil }
            let count = Int(bytesFilled) / MemoryLayout<proc_fdinfo>.stride
            guard count == buffer.count else { return count }
            buffer = [proc_fdinfo](repeating: proc_fdinfo(), count: buffer.count * 2)
        }
    }

    static func fileDescriptorCount(of pid: pid_t) -> Int? {
        var buffer: [proc_fdinfo] = []
        return fileDescriptors(of: pid, into: &buffer)
    }

    static func socketInfo(pid: pid_t, fd: Int32) -> socket_fdinfo? {
        var info = socket_fdinfo()
        let size = Int32(MemoryLayout<socket_fdinfo>.size)
        guard proc_pidfdinfo(pid, fd, PROC_PIDFDSOCKETINFO, &info, size) == size else { return nil }
        return info
    }

    static func bsdInfo(pid: pid_t) -> proc_bsdinfo? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return info
    }

    static func executablePath(pid: pid_t) -> String? {
        var buffer = [UInt8](repeating: 0, count: Int(MAXPATHLEN) * 4)
        let length = buffer.withUnsafeMutableBytes { raw in
            proc_pidpath(pid, raw.baseAddress, UInt32(raw.count))
        }
        guard length > 0 else { return nil }
        return String(decoding: buffer.prefix(Int(length)), as: UTF8.self)
    }

    static func workingDirectory(pid: pid_t) -> String? {
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }
        let path = string(fromCString: info.pvi_cdir.vip_path)
        return path.isEmpty ? nil : path
    }

    /// Decodes a fixed-size C char array (imported as a tuple) up to its first NUL.
    static func string<CCharTuple>(fromCString tuple: CCharTuple) -> String {
        withUnsafeBytes(of: tuple) { bytes in
            String(decoding: bytes.prefix { byte in byte != 0 }, as: UTF8.self)
        }
    }
}
