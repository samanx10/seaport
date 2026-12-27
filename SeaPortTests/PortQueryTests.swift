import XCTest
@testable import SeaPortCore

final class PortQueryTests: XCTestCase {

    private func port(_ number: UInt16, framework: FrameworkHint? = nil, category: ProcessCategory? = nil) -> PortInfo {
        PortInfo(
            port: number,
            pid: Int32(number),
            processName: "node",
            user: "me",
            protocolKind: .ipv4,
            firstSeenAt: Date(timeIntervalSince1970: 0),
            enrichment: framework == nil && category == nil ? nil : Enrichment(framework: framework, category: category)
        )
    }

    func testFrameworkBreaksTiesBetweenGroupsClaimingSamePort() {
        let react = PortGroup(name: "React", ports: [3000], presetId: "preset.react")
        let next = PortGroup(name: "Next", ports: [3000], presetId: "preset.nextjs")

        XCTAssertEqual(PortQuery.bestGroup(for: port(3000, framework: .nextjs), candidates: [react, next])?.id, next.id)
        XCTAssertEqual(PortQuery.bestGroup(for: port(3000), candidates: [react, next])?.id, react.id)
        XCTAssertNil(PortQuery.bestGroup(for: port(4000), candidates: [react, next]))
    }

    func testSectionsPutGroupsFirstAndEachPortOnce() {
        let pinned = PortGroup(name: "Pinned", ports: [3000])
        let query = PortQuery(pinnedGroups: [pinned])
        let sections = query.sections(for: [port(3000), port(5432, category: .database), port(8080)])

        XCTAssertEqual(sections.map(\.titleKey), ["Pinned", "database", "unknown"])
        XCTAssertEqual(sections.flatMap(\.ports).map(\.port), [3000, 5432, 8080])
    }

    func testPinnedGroupOverridesRangeAndServerFilter() {
        let query = PortQuery(
            minPort: 1024,
            showsOnlyRealServers: true,
            pinnedGroups: [PortGroup(name: "Web", ports: [80, 5000])]
        )
        let visible = query.apply(to: [port(80), port(443), port(5000, category: .system), port(6000, category: .system)])

        XCTAssertEqual(visible.map(\.port), [80, 5000])
    }

    func testPortListParsesPortsAndRanges() {
        let parsed = PortList.parse("3000, 5173;8000-8999 9000–9001")
        XCTAssertEqual(parsed?.ports, [3000, 5173])
        XCTAssertEqual(parsed?.ranges, [PortRange(min: 8000, max: 8999), PortRange(min: 9000, max: 9001)])
    }

    func testPortListRejectsInvalidInput() {
        for input in ["", "  ", "0", "70000", "abc", "10-5", "1-2-3"] {
            XCTAssertNil(PortList.parse(input), input)
        }
    }

    func testPortListDescriptionRoundTrips() {
        let group = PortGroup(name: "G", ports: [3000], ranges: [PortRange(min: 8000, max: 8010)])
        XCTAssertEqual(group.portListDescription, "3000, 8000-8010")
        XCTAssertEqual(PortList.parse(group.portListDescription)?.ranges, group.ranges)
        XCTAssertEqual(PortGroup(name: "Empty").portListDescription, "-")
    }
}
