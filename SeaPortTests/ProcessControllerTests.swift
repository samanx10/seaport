import XCTest
@testable import SeaPortCore

final class ProcessControllerTests: XCTestCase {

    // MARK: - Inspect

    func testInspectAgainstSelfReturnsDetails() async throws {
        let selfPid = getpid()

        let details = try await ProcessController().inspect(pid: selfPid)

        XCTAssertEqual(details.pid, selfPid)
        XCTAssertGreaterThan(details.openFileCount, 0, "Self has at least stdin/stdout/stderr open")
        let commandPath = try XCTUnwrap(details.commandPath)
        XCTAssertTrue(commandPath.hasPrefix("/"))
        XCTAssertEqual(details.workingDirectory, FileManager.default.currentDirectoryPath)
    }

    func testInspectNonexistentPidReturnsEmptyDetails() async throws {
        let details = try await ProcessController().inspect(pid: Int32.max)

        XCTAssertNil(details.commandPath)
        XCTAssertNil(details.workingDirectory)
        XCTAssertEqual(details.openFileCount, 0)
    }

    // MARK: - Kill

    func testKillNonexistentPidReturnsNotFound() async {
        // PIDs are 32-bit on macOS; 2^31-1 is essentially guaranteed unused.
        let result = await ProcessController().kill(pid: Int32.max)

        XCTAssertEqual(result, .notFound)
    }

    func testKillLaunchdIsRefused() async {
        let result = await ProcessController().kill(pid: 1)

        XCTAssertEqual(result, .requiresPrivileges)
    }

    func testKillWithSignalZeroOnSelfSucceeds() async {
        // Signal 0 checks deliverability without sending anything.
        let result = await ProcessController().kill(pid: getpid(), signal: 0)

        XCTAssertEqual(result, .ok)
    }
}
