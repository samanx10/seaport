import Darwin
import Foundation

/// Reads a process's launch arguments via `sysctl(KERN_PROCARGS2)`.
/// More reliable than `ps -o command=` because it sees the original
/// argv even after the process has overwritten `argv[0]` (Node, Python,
/// and Ruby do this routinely).
///
/// Layout returned by the kernel:
///
///   [argc:Int32]
///   [exec_path]              // NUL-terminated absolute path
///   [padding NULs]           // align to next argument
///   [argv[0]] [argv[1]] ...  // each NUL-terminated
///   [envp[0]] [envp[1]] ...  // env vars, ignored
///
/// Returns the parsed argv array (which includes argv[0]). The
/// executable path is exposed separately.
public enum ProcessArgsService {

    public struct Result: Equatable, Sendable {
        public let executablePath: String
        public let arguments: [String]
    }

    public static func read(pid: Int32) -> Result? {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = 0
        guard sysctl(&mib, UInt32(mib.count), nil, &size, nil, 0) == 0, size > 4 else {
            return nil
        }
        var buf = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, UInt32(mib.count), &buf, &size, nil, 0) == 0 else {
            return nil
        }
        return parse(buffer: buf, length: size)
    }

    /// Pure parser, factored out so tests can drive it with synthetic
    /// fixtures (the real syscall isn't replayable in unit tests).
    static func parse(buffer: [UInt8], length: Int) -> Result? {
        guard length >= 4, length <= buffer.count else { return nil }

        let argc = Int(buffer.withUnsafeBytes { $0.load(as: Int32.self) })
        guard argc > 0 else { return nil }

        let body = buffer[4..<length]
        let execEnd = body.firstIndex(of: 0) ?? body.endIndex
        guard let executablePath = String(bytes: body[..<execEnd], encoding: .utf8),
              !executablePath.isEmpty
        else { return nil }

        let argvStart = body[execEnd...].firstIndex { $0 != 0 } ?? body.endIndex
        // Empty subsequences are kept because `""` is a valid argument; the
        // final split element holds the environment and is dropped by `prefix`.
        let arguments = body[argvStart...]
            .split(separator: 0, maxSplits: argc, omittingEmptySubsequences: false)
            .prefix(argc)
            .compactMap { String(bytes: $0, encoding: .utf8) }

        return Result(executablePath: executablePath, arguments: arguments)
    }
}
