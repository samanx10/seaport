import XCTest
@testable import SeaPortCore

// MARK: - Pure URL extraction

final class CloudflaredProviderTests: XCTestCase {

    func testExtractsURLFromTypicalLogLine() {
        let line = "2024-01-15T10:23:45Z INF |  https://foo-bar-baz.trycloudflare.com"
        let url = CloudflaredProvider.extractURL(from: line)
        XCTAssertEqual(url?.absoluteString, "https://foo-bar-baz.trycloudflare.com")
    }

    func testExtractsURLWithMixedCaseSubdomain() {
        let line = "info: https://Abc123-Xyz.trycloudflare.com is ready"
        let url = CloudflaredProvider.extractURL(from: line)
        XCTAssertEqual(url?.absoluteString, "https://Abc123-Xyz.trycloudflare.com")
    }

    func testIgnoresNonTrycloudflareURLs() {
        let line = "visit https://example.com for docs"
        XCTAssertNil(CloudflaredProvider.extractURL(from: line))
    }

    func testIgnoresLineWithoutURL() {
        XCTAssertNil(CloudflaredProvider.extractURL(from: "just a log line"))
    }

    func testBinaryPathIsExecutableWhenFound() {
        if let path = TunnelBinary.path(named: CloudflaredProvider.executable) {
            XCTAssertTrue(FileManager.default.isExecutableFile(atPath: path))
        }
    }
}

// MARK: - Line buffering

final class LineBufferTests: XCTestCase {

    func testJoinsLineSplitAcrossChunks() {
        var buffer = LineBuffer()
        XCTAssertEqual(buffer.append(Data("INF https://abc.trycl".utf8)), [])
        XCTAssertEqual(buffer.append(Data("oudflare.com\nnext".utf8)), ["INF https://abc.trycloudflare.com"])
        XCTAssertEqual(buffer.flush(), ["next"])
    }

    func testSplitsMultipleLinesAndSkipsBlankOnes() {
        var buffer = LineBuffer()
        XCTAssertEqual(buffer.append(Data("a\n\nb\n".utf8)), ["a", "b"])
        XCTAssertEqual(buffer.flush(), [])
    }

    func testKeepsMultibyteCharacterSplitAcrossChunks() {
        let bytes = Array("é\n".utf8)
        var buffer = LineBuffer()
        XCTAssertEqual(buffer.append(Data(bytes[..<1])), [])
        XCTAssertEqual(buffer.append(Data(bytes[1...])), ["é"])
    }

    func testFlushesOverlongLineInsteadOfGrowingForever() {
        var buffer = LineBuffer()
        let long = String(repeating: "x", count: LineBuffer.maxPendingBytes + 1)
        XCTAssertEqual(buffer.append(Data(long.utf8)), [long])
        XCTAssertEqual(buffer.flush(), [])
    }
}

// MARK: - Process plumbing

final class TunnelProcessesTests: XCTestCase {

    func testReportsAuthFailureFromFinalUnterminatedLineBeforeExit() async throws {
        let processes = TunnelProcesses(locate: { _ in "/bin/sh" })
        let stream = processes.launch(
            "sh",
            arguments: ["-c", "printf 'starting\\nERR_NGROK_4018 authentication failed'; exit 1"],
            port: 3000,
            parseLine: { line in
                if NgrokProvider.indicatesAuthFailure(line) { throw TunnelFailure.needsAuthtoken }
                return nil
            }
        )

        do {
            for try await _ in stream {}
            XCTFail("Expected the stream to fail")
        } catch {
            XCTAssertEqual(error as? TunnelFailure, .needsAuthtoken)
        }
    }

    func testReportsExitStatusAfterYieldingURL() async throws {
        let processes = TunnelProcesses(locate: { _ in "/bin/sh" })
        let stream = processes.launch(
            "sh",
            arguments: ["-c", "echo https://abc.trycloudflare.com; exit 3"],
            port: 3000,
            parseLine: { CloudflaredProvider.extractURL(from: $0) }
        )

        var urls: [URL] = []
        do {
            for try await url in stream { urls.append(url) }
            XCTFail("Expected the stream to fail")
        } catch {
            XCTAssertEqual(error as? TunnelFailure, .exited(status: 3))
        }
        XCTAssertEqual(urls.map(\.absoluteString), ["https://abc.trycloudflare.com"])
    }

    func testMissingBinaryFailsImmediately() async {
        let processes = TunnelProcesses(locate: { _ in nil })
        do {
            for try await _ in processes.launch("nope", arguments: [], port: 3000, parseLine: { _ in nil }) {}
            XCTFail("Expected the stream to fail")
        } catch {
            XCTAssertEqual(error as? TunnelFailure, .error("nope is not installed."))
        }
    }
}

// MARK: - TunnelStore state machine

@MainActor
final class TunnelStoreTests: XCTestCase {

    func testStartTransitionsToStartingThenRunning() async throws {
        let url = try XCTUnwrap(URL(string: "https://mock.trycloudflare.com"))
        let store = try makeStore(MockTunnelProvider(urls: [url]))
        await store.refreshInstallState()

        store.start(port: 3000)
        XCTAssertEqual(store.tunnels[3000]?.status, .starting)

        try await waitUntil { store.tunnels[3000]?.status == .running(url) }
        XCTAssertEqual(store.tunnels[3000]?.providerID, .cloudflared)
    }

    func testStreamFailureBecomesTypedFailedStatus() async throws {
        let store = try makeStore(MockTunnelProvider(failure: TunnelFailure.needsAuthtoken))
        await store.refreshInstallState()

        store.start(port: 3000)

        try await waitUntil { store.tunnels[3000]?.status == .failed(.needsAuthtoken) }
    }

    func testUntypedErrorBecomesFailureMessage() async throws {
        let store = try makeStore(MockTunnelProvider(failure: NgrokProvider.Failure.emptyToken))
        await store.refreshInstallState()

        store.start(port: 3000)

        try await waitUntil { store.tunnels[3000]?.status == .failed(.error("Token is empty.")) }
    }

    func testStopRemovesTunnelEntryAndStopsProvider() async throws {
        let provider = MockTunnelProvider(urls: [try XCTUnwrap(URL(string: "https://x.trycloudflare.com"))])
        let store = try makeStore(provider)
        await store.refreshInstallState()
        store.start(port: 3000)
        try await waitUntil { store.tunnels[3000]?.status != .starting }

        store.stop(port: 3000)

        XCTAssertNil(store.tunnels[3000])
        XCTAssertEqual(provider.stoppedPorts, [3000])
        XCTAssertFalse(store.hasPendingWork)
    }

    func testStartWhenProviderIsNotInstalledIsANoOp() async throws {
        let store = try makeStore(MockTunnelProvider(installed: false))
        await store.refreshInstallState()

        store.start(port: 3000)
        XCTAssertNil(store.tunnels[3000])
        XCTAssertFalse(store.isActiveProviderInstalled)
    }

    func testAutoPrefersFirstInstalledProvider() async throws {
        let store = try makeStore(
            MockTunnelProvider(installed: false),
            MockAuthtokenTunnelProvider()
        )
        await store.refreshInstallState()

        XCTAssertEqual(store.activeProvider?.id, .ngrok)
        XCTAssertTrue(store.isActiveProviderInstalled)
    }

    func testSaveAuthtokenUsesProviderCapability() async throws {
        let provider = MockAuthtokenTunnelProvider()
        let store = try makeStore(provider)

        let error = await store.saveNgrokAuthtoken("secret-token", retryPort: nil)

        XCTAssertNil(error)
        XCTAssertEqual(provider.savedToken, "secret-token")
    }

    func testToggleStartsThenStops() async throws {
        let url = try XCTUnwrap(URL(string: "https://x.trycloudflare.com"))
        let store = try makeStore(MockTunnelProvider(urls: [url]))
        await store.refreshInstallState()

        store.toggle(port: 3000)
        XCTAssertNotNil(store.tunnels[3000])

        store.toggle(port: 3000)
        XCTAssertNil(store.tunnels[3000])
    }

    func testPruneRemovesTunnelsForDisappearedPorts() async throws {
        let url = try XCTUnwrap(URL(string: "https://a.trycloudflare.com"))
        let store = try makeStore(MockTunnelProvider(urls: [url]))
        await store.refreshInstallState()

        store.start(port: 3000)
        store.start(port: 4000)
        XCTAssertEqual(store.tunnels.count, 2)

        store.prune(livePorts: [3000])

        XCTAssertNotNil(store.tunnels[3000])
        XCTAssertNil(store.tunnels[4000])
    }

    // MARK: - Helpers

    private func makeStore(_ providers: any TunnelProvider...) throws -> TunnelStore {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString))
        return TunnelStore(providers: providers, settings: SettingsStore(userDefaults: defaults))
    }

    private func waitUntil(
        timeout: TimeInterval = 1.0,
        _ condition: @MainActor () -> Bool
    ) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Condition not met within \(timeout)s")
    }
}

// MARK: - Mocks

/// Yields scripted URLs, then either fails or stays open until stopped.
final class MockTunnelProvider: TunnelProvider, @unchecked Sendable {
    let id = TunnelProviderID.cloudflared
    let displayName = "Mock Tunnel"
    let isInstalled: Bool
    private(set) var stoppedPorts: [UInt16] = []

    private let urls: [URL]
    private let failure: Error?

    init(installed: Bool = true, urls: [URL] = [], failure: Error? = nil) {
        self.isInstalled = installed
        self.urls = urls
        self.failure = failure
    }

    func installHint() -> InstallHint {
        InstallHint(command: "echo mock")
    }

    func start(port: UInt16) -> TunnelURLStream {
        AsyncThrowingStream { continuation in
            urls.forEach { continuation.yield($0) }
            if let failure { continuation.finish(throwing: failure) }
        }
    }

    func stop(port: UInt16) {
        stoppedPorts.append(port)
    }
}

final class MockAuthtokenTunnelProvider: TunnelProvider, AuthtokenConfiguring, @unchecked Sendable {
    let id = TunnelProviderID.ngrok
    let displayName = "Mock ngrok"
    let isInstalled = true
    private(set) var savedToken: String?

    func installHint() -> InstallHint {
        InstallHint(command: "echo mock")
    }

    func start(port: UInt16) -> TunnelURLStream {
        AsyncThrowingStream { $0.finish() }
    }

    func stop(port: UInt16) {}

    func saveAuthtoken(_ token: String) async throws {
        savedToken = token
    }
}
