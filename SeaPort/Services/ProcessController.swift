import Darwin

/// Result of a kill attempt. Surfaced to the UI so it can show the right
/// message without prompting for sudo (per ARCHITECTURE §9).
public enum KillResult: Equatable, Sendable {
    case ok
    /// EPERM, typically a root-owned process.
    case requiresPrivileges
    /// ESRCH, the pid is already gone.
    case notFound
    case failed(String)
}

public struct ProcessDetails: Equatable, Sendable {
    public let pid: Int32
    public let commandPath: String?
    public let workingDirectory: String?
    public let openFileCount: Int
}

/// Signals and inspects processes with direct syscalls, no subprocesses.
public struct ProcessController: Sendable {
    public init() {}

    public func kill(pid: Int32, signal: Int32 = SIGTERM) async -> KillResult {
        guard pid > 1 else { return .requiresPrivileges }
        guard Darwin.kill(pid, signal) != 0 else { return .ok }
        let code = errno
        switch code {
        case EPERM: return .requiresPrivileges
        case ESRCH: return .notFound
        default: return .failed(String(cString: strerror(code)))
        }
    }

    /// Fields the caller may not read (e.g. another user's process) come back
    /// nil or zero rather than failing the whole inspection.
    public func inspect(pid: Int32) async throws -> ProcessDetails {
        try Task.checkCancellation()
        return ProcessDetails(
            pid: pid,
            commandPath: Libproc.executablePath(pid: pid),
            workingDirectory: Libproc.workingDirectory(pid: pid),
            openFileCount: Libproc.fileDescriptorCount(of: pid) ?? 0
        )
    }
}
