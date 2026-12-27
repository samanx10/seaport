import XCTest
@testable import SeaPortCore

final class EnrichmentCoordinatorTests: XCTestCase {

    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)

    private func port(_ p: UInt16, processName: String = "n") -> PortInfo {
        PortInfo(
            port: p, pid: 1000, processName: processName,
            user: "u", protocolKind: .ipv4, firstSeenAt: t0, enrichment: nil
        )
    }

    func testFansOutToAllProvidersAndMerges() async {
        let coord = EnrichmentCoordinator(providers: [
            FixedProvider(value: Enrichment(framework: .nextjs)),
            FixedProvider(value: Enrichment(projectName: "my-app")),
        ])

        let result = await coord.enrich(port(3000))
        XCTAssertEqual(result.framework, .nextjs)
        XCTAssertEqual(result.projectName, "my-app")
        XCTAssertEqual(result.category, .devServer)
    }

    func testLaterProviderWinsRegardlessOfCompletionOrder() async {
        let coord = EnrichmentCoordinator(providers: [
            FixedProvider(value: Enrichment(framework: .express, projectName: "first")),
            FixedProvider(value: Enrichment(framework: .nextjs, projectName: "second"), delay: .milliseconds(30)),
        ])

        let result = await coord.enrich(port(3000))
        XCTAssertEqual(result.framework, .nextjs)
        XCTAssertEqual(result.projectName, "second")
    }

    func testUnknownFrameworkNeverOverridesSpecificOne() async {
        let coord = EnrichmentCoordinator(providers: [
            FixedProvider(value: Enrichment(framework: .vite)),
            FixedProvider(value: Enrichment(framework: .unknown)),
        ])

        let result = await coord.enrich(port(5173, processName: "node"))
        XCTAssertEqual(result.framework, .vite)
    }

    func testClassifiesWithoutFramework() async {
        let coord = EnrichmentCoordinator(providers: [FixedProvider(value: Enrichment())])
        let result = await coord.enrich(port(5432, processName: "postgres"))
        XCTAssertEqual(result.category, .database)
    }
}

struct FixedProvider: EnrichmentProvider {
    let value: Enrichment
    var delay: Duration = .zero

    func enrich(_ port: PortInfo) async -> Enrichment {
        if delay > .zero { try? await Task.sleep(for: delay) }
        return value
    }
}
