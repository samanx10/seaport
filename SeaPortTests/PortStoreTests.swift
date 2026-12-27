import XCTest
@testable import SeaPortCore

@MainActor
final class PortStoreTests: XCTestCase {

    // MARK: - Fixtures

    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)
    private let t1 = Date(timeIntervalSince1970: 1_700_000_060)
    private let t2 = Date(timeIntervalSince1970: 1_700_000_120)

    private func port(
        _ port: UInt16,
        pid: Int32 = 1000,
        name: String = "proc",
        firstSeenAt: Date? = nil
    ) -> PortInfo {
        PortInfo(
            port: port,
            pid: pid,
            processName: name,
            user: "user",
            protocolKind: .ipv4,
            firstSeenAt: firstSeenAt ?? t0,
            enrichment: nil
        )
    }

    private func makeStore(
        minPort: UInt16 = 1024,
        blocklist: [String] = [],
        _ ports: [PortInfo] = []
    ) -> PortStore {
        let source = ScriptedSource(scripts: [ports])
        let scanner = PortScanner(source: source)
        let settings = SettingsStore(minPort: minPort, processBlocklist: blocklist)
        let store = PortStore(scanner: scanner, settings: settings)
        store.receive(ports)
        return store
    }

    // MARK: - Filters

    func testMinPortFilterExcludesBelowThreshold() {
        let store = makeStore(minPort: 1024, [
            port(80, name: "nginx"),
            port(443, name: "nginx"),
            port(3000, name: "node"),
            port(8080, name: "node"),
        ])

        let result = store.filteredPorts
        XCTAssertEqual(result.map(\.port), [3000, 8080])
    }

    func testBlocklistIsCaseInsensitive() {
        let store = makeStore(blocklist: ["RapportD"], [
            port(3000, name: "node"),
            port(4000, name: "rapportd"),
            port(5000, name: "Rapportd"),
        ])

        let result = store.filteredPorts
        XCTAssertEqual(result.map(\.port), [3000])
    }

    func testDefaultBlocklistHidesSystemNoise() {
        let source = ScriptedSource(scripts: [])
        let scanner = PortScanner(source: source)
        let settings = SettingsStore()   // defaults
        let store = PortStore(scanner: scanner, settings: settings)
        store.receive([
            port(3000, name: "node"),
            port(4000, name: "rapportd"),
            port(5000, name: "ControlCenter"),
        ])

        XCTAssertEqual(store.filteredPorts.map(\.port), [3000])
    }

    // MARK: - Search

    func testSearchByPortNumberSubstring() {
        let store = makeStore([
            port(3000, name: "node"),
            port(3001, name: "node"),
            port(8080, name: "python"),
        ])
        store.searchText = "300"

        XCTAssertEqual(store.filteredPorts.map(\.port), [3000, 3001])
    }

    func testSearchByProcessNameIsCaseInsensitive() {
        let store = makeStore([
            port(3000, name: "Node"),
            port(3001, name: "python"),
        ])
        store.searchText = " nOD "

        XCTAssertEqual(store.filteredPorts.map(\.port), [3000])
    }

    func testSearchByPid() {
        let store = makeStore([
            port(3000, pid: 1234, name: "a"),
            port(3001, pid: 5678, name: "b"),
            port(3002, pid: 1299, name: "c"),
        ])
        store.searchText = "12"   // matches 1234 and 1299

        XCTAssertEqual(store.filteredPorts.map(\.port), [3000, 3002])
    }

    func testSearchByFrameworkLabelInListAndSections() {
        let astro = port(4321, name: "node")
        let next = port(3000, name: "node")
        let store = makeStore([astro, next, port(8080, name: "node")])
        store.searchText = "AsTr"
        XCTAssertTrue(store.filteredPorts.isEmpty)

        store.applyEnrichment(id: astro.id, enrichment: Enrichment(framework: .astro, category: .devServer))
        store.applyEnrichment(id: next.id, enrichment: Enrichment(framework: .nextjs, category: .devServer))

        XCTAssertEqual(store.filteredPorts.map(\.port), [4321])
        XCTAssertEqual(store.sectionedPorts.flatMap(\.ports).map(\.port), [4321])

        store.searchText = "Next.J"
        XCTAssertEqual(store.filteredPorts.map(\.port), [3000])
        XCTAssertEqual(store.sectionedPorts.flatMap(\.ports).map(\.port), [3000])
    }

    func testSearchByFullProjectNameInListAndSections() {
        let astro = port(4321, name: "node")
        let store = makeStore([astro, port(3000, name: "node")])
        store.applyEnrichment(id: astro.id, enrichment: Enrichment(
            framework: .astro,
            projectName: "alebenassi-com",
            category: .devServer
        ))

        for query in ["aleben", "NASSI-COM"] {
            store.searchText = query
            XCTAssertEqual(store.filteredPorts.map(\.port), [4321])
            XCTAssertEqual(store.sectionedPorts.flatMap(\.ports).map(\.port), [4321])
        }
    }

    func testEmptySearchReturnsAll() {
        let store = makeStore([
            port(3000, name: "a"),
            port(4000, name: "b"),
        ])
        store.searchText = "   "   // whitespace only

        XCTAssertEqual(store.filteredPorts.count, 2)
    }

    // MARK: - Sort

    func testPortAscendingByDefault() {
        let store = makeStore([
            port(8080, name: "a"),
            port(3000, name: "b"),
            port(5173, name: "c"),
        ])

        XCTAssertEqual(store.filteredPorts.map(\.port), [3000, 5173, 8080])
    }

    func testPortDescending() {
        let store = makeStore([
            port(3000, name: "a"),
            port(8080, name: "b"),
            port(5173, name: "c"),
        ])
        store.sortMode = .portDescending

        XCTAssertEqual(store.filteredPorts.map(\.port), [8080, 5173, 3000])
    }

    func testSortByProcessName() {
        let store = makeStore([
            port(3000, name: "zebra"),
            port(4000, name: "apple"),
            port(5000, name: "mango"),
        ])
        store.sortMode = .processName

        XCTAssertEqual(store.filteredPorts.map(\.processName), ["apple", "mango", "zebra"])
    }

    func testSortByFirstSeenDescending() {
        let store = makeStore([
            port(3000, name: "a", firstSeenAt: t0),
            port(4000, name: "b", firstSeenAt: t2),
            port(5000, name: "c", firstSeenAt: t1),
        ])
        store.sortMode = .firstSeenDescending

        XCTAssertEqual(store.filteredPorts.map(\.port), [4000, 5000, 3000])
    }

    // MARK: - Filter + search composition

    func testFilterAndSearchComposeCorrectly() {
        let store = makeStore(minPort: 1024, blocklist: ["rapportd"], [
            port(80, name: "nginx"),           // below minPort
            port(3000, name: "rapportd"),      // blocklisted
            port(3001, name: "node"),          // matches
            port(4000, name: "Node"),          // matches
            port(5000, name: "python"),        // doesn't match search
        ])
        store.searchText = "node"

        XCTAssertEqual(store.filteredPorts.map(\.port), [3001, 4000])
    }

    // MARK: - Integration with scanner

    func testStoreReceivesSnapshotsFromScanner() async throws {
        let expected = [port(3000, name: "node")]
        let source = ScriptedSource(scripts: [expected])
        let scanner = PortScanner(source: source)
        let settings = SettingsStore(minPort: 0)
        let store = PortStore(scanner: scanner, settings: settings)

        store.start()
        defer { store.stop() }

        await scanner.refreshNow()

        // Wait for the subscription task to deliver the snapshot.
        try await waitUntil(timeout: 1.0) {
            store.ports.count == 1
        }

        XCTAssertEqual(store.ports.map(\.port), [3000])
        XCTAssertNotNil(store.lastRefreshAt)
    }

    func testFailedScanKeepsLastGoodRowsUntilRecovery() async throws {
        let source = IntermittentSource(row: port(3000))
        let settings = SettingsStore(minPort: 0)
        settings.refreshInterval = .manual
        let store = PortStore(scanner: PortScanner(source: source), settings: settings)
        store.start()
        defer { store.stop() }

        await store.refreshNow()
        try await waitUntil(timeout: 1) { store.lastRefreshAt != nil }
        let lastSuccess = store.lastRefreshAt
        await store.refreshNow()
        try await waitUntil(timeout: 1) { store.scanFailed }
        XCTAssertEqual(store.lastRefreshAt, lastSuccess)
        XCTAssertEqual(store.filteredPorts.map(\.port), [3000])

        await store.refreshNow()
        try await waitUntil(timeout: 1) { !store.scanFailed }
        XCTAssertTrue(store.filteredPorts.isEmpty)
    }

    func testScanningWaitsForPopoverWhenNothingIsVisible() async throws {
        let settings = SettingsStore(minPort: 0)
        settings.refreshInterval = .s1
        settings.badgeMode = .hidden
        let store = PortStore(scanner: PortScanner(source: ScriptedSource(scripts: [[port(3000)]])), settings: settings)
        store.start()
        defer { store.stop() }

        try await Task.sleep(for: .milliseconds(200))
        XCTAssertNil(store.lastRefreshAt)

        store.setPopoverVisible(true)
        try await waitUntil(timeout: 1) { store.ports.count == 1 }
    }

    func testManualRefreshUpdatesTimestampAfterStoreRestarts() async throws {
        let scanner = PortScanner(source: ScriptedSource(scripts: [[]]))
        let settings = SettingsStore(minPort: 0)
        settings.refreshInterval = .manual
        let store = PortStore(scanner: scanner, settings: settings)

        store.start()
        await store.refreshNow()
        try await waitUntil(timeout: 1) { store.lastRefreshAt != nil }
        let first = try XCTUnwrap(store.lastRefreshAt)

        store.stop()
        store.start()
        defer { store.stop() }
        await store.refreshNow()
        try await waitUntil(timeout: 1) { (store.lastRefreshAt ?? .distantPast) > first }
        XCTAssertTrue(store.ports.isEmpty)
    }

    func testChurnOnlyEnrichesLivePortOnceAndCancelsRemovedPort() async throws {
        let stable = port(3000)
        let transient = port(3001)
        let provider = DelayedProvider()
        let store = PortStore(
            scanner: PortScanner(source: FailingSource()),
            settings: SettingsStore(minPort: 0),
            enrichmentCoordinator: EnrichmentCoordinator(providers: [provider])
        )
        store.receive([stable, transient])
        try await waitUntil(timeout: 1) { provider.calls.count == 2 }

        store.receive([stable])
        store.receive([stable, transient])
        try await waitUntil(timeout: 1) { provider.calls.count >= 3 }
        try await waitUntil(timeout: 1) { store.ports.allSatisfy { $0.enrichment != nil } }

        XCTAssertEqual(provider.calls.filter { $0 == stable.port }.count, 1)
        XCTAssertEqual(provider.calls.filter { $0 == transient.port }.count, 2)
        XCTAssertEqual(provider.cancelled, [transient.port])
    }

    func testEnrichmentConcurrencyIsBounded() async throws {
        let counter = EnrichmentConcurrencyCounter()
        let coordinator = EnrichmentCoordinator(providers: [ConcurrencyTrackingProvider(counter: counter)])
        let ports = (0..<12).map { port(UInt16(3000 + $0), pid: Int32(1000 + $0)) }
        let store = PortStore(
            scanner: PortScanner(source: FailingSource()),
            settings: SettingsStore(minPort: 0),
            enrichmentCoordinator: coordinator
        )

        store.receive(ports)
        try await waitUntil(timeout: 2) { store.ports.allSatisfy { $0.enrichment != nil } }

        let maximum = await counter.maximumConcurrent()
        XCTAssertEqual(maximum, 4)
    }

    func testReplacedPortWaitsForCancelledEnrichmentAndRejectsStaleResult() async throws {
        let provider = FirstSeenEnrichmentProvider()
        let store = PortStore(
            scanner: PortScanner(source: FailingSource()),
            settings: SettingsStore(minPort: 0),
            enrichmentCoordinator: EnrichmentCoordinator(providers: [provider])
        )
        let original = port(3000, firstSeenAt: t0)
        let replacement = port(3000, firstSeenAt: t1)

        store.receive([original])
        try await waitUntil(timeout: 1) { provider.calls == 1 }
        store.receive([replacement])
        try await waitUntil(timeout: 2) {
            store.ports.first?.enrichment?.projectName == "replacement"
        }

        XCTAssertEqual(provider.calls, 2)
        XCTAssertEqual(store.ports.first?.firstSeenAt, t1)
        XCTAssertEqual(store.ports.first?.enrichment?.projectName, "replacement")
    }

    func testCachedSectionsFollowGroupEditsAndSortChanges() {
        let store = makeStore([port(3000), port(3001)])
        XCTAssertEqual(store.sectionedPorts.flatMap(\.ports).map(\.port), [3000, 3001])

        store.sortMode = .portDescending
        XCTAssertEqual(store.sectionedPorts.flatMap(\.ports).map(\.port), [3001, 3000])

        store.settings.portGroups = [PortGroup(name: "Pinned", ports: [3000])]
        XCTAssertEqual(store.sectionedPorts.flatMap(\.ports).map(\.port), [3000, 3001])
        XCTAssertEqual(store.sectionedPorts.first?.titleKey, "Pinned")
    }

    // MARK: - Lifecycle

    func testStartIsIdempotent() {
        let store = makeStore([])
        store.start()
        store.start()   // must not crash
        store.stop()
    }

    func testStopWithoutStartIsSafe() {
        let store = makeStore([])
        store.stop()
        store.stop()
    }

    func testStopBeforeStartCancelsEnrichmentJobs() async throws {
        let provider = DelayedProvider()
        let store = PortStore(
            scanner: PortScanner(source: FailingSource()),
            settings: SettingsStore(minPort: 0),
            enrichmentCoordinator: EnrichmentCoordinator(providers: [provider])
        )
        store.receive([port(3000)])
        try await waitUntil(timeout: 1) { provider.calls.count == 1 }

        store.stop()

        try await waitUntil(timeout: 1) { provider.cancelled.count == 1 }
        XCTAssertNil(store.ports.first?.enrichment)
    }

    // MARK: - Helpers

    @MainActor
    private func waitUntil(
        timeout: TimeInterval,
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

@MainActor
private final class DelayedProvider: EnrichmentProvider {
    private(set) var calls: [UInt16] = []
    private(set) var cancelled: [UInt16] = []

    func enrich(_ port: PortInfo) async -> Enrichment {
        calls.append(port.port)
        do {
            try await Task.sleep(for: .milliseconds(120))
        } catch {
            cancelled.append(port.port)
        }
        return Enrichment(projectName: "fixture")
    }
}

private actor EnrichmentConcurrencyCounter {
    private var active = 0
    private var maximum = 0

    func started() {
        active += 1
        maximum = max(maximum, active)
    }

    func finished() {
        active -= 1
    }

    func maximumConcurrent() -> Int { maximum }
}

private struct ConcurrencyTrackingProvider: EnrichmentProvider {
    let counter: EnrichmentConcurrencyCounter

    func enrich(_ port: PortInfo) async -> Enrichment {
        await counter.started()
        try? await Task.sleep(for: .milliseconds(25))
        await counter.finished()
        return Enrichment(projectName: "fixture")
    }
}

@MainActor
private final class FirstSeenEnrichmentProvider: EnrichmentProvider {
    private(set) var calls = 0

    func enrich(_ port: PortInfo) async -> Enrichment {
        calls += 1
        do {
            try await Task.sleep(for: .milliseconds(120))
        } catch {}
        return Enrichment(projectName: port.firstSeenAt.timeIntervalSince1970 == 1_700_000_000 ? "stale" : "replacement")
    }
}

private actor IntermittentSource: PortSource {
    let row: PortInfo
    private var attempt = 0

    init(row: PortInfo) { self.row = row }

    func snapshot() throws -> [PortInfo] {
        attempt += 1
        switch attempt {
        case 1: return [row]
        case 2: throw CocoaError(.fileReadUnknown)
        default: return []
        }
    }
}
