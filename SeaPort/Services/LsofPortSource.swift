import Foundation

/// Fallback source for when libproc can't read the process table. Runs
/// `/usr/sbin/lsof` by absolute path and surfaces subprocess errors to the caller.
public struct LsofPortSource: PortSource {

    public init() {}

    public func snapshot() async throws -> [PortInfo] {
        let result = try await Subprocess.run(
            path: "/usr/sbin/lsof",
            arguments: ["-iTCP", "-sTCP:LISTEN", "-nP", "-F", "pcLftPn"]
        )
        // lsof exits 1 when no files match (e.g. no listeners).
        guard result.exitCode == 0 || result.exitCode == 1 else {
            throw Failure.nonZeroExit(status: result.exitCode, stderr: result.stderr)
        }
        return LsofParser.parse(result.stdout, now: Date())
    }

    public enum Failure: Error {
        case nonZeroExit(status: Int32, stderr: String)
    }
}
