import XCTest
@testable import SeaPortCore

final class ScanCadenceTests: XCTestCase {

    private func interval(
        _ refresh: RefreshInterval,
        badge: BadgeMode = .count,
        visible: Bool = false,
        away: Bool = false
    ) -> Duration? {
        ScanCadence.interval(for: .init(
            refreshInterval: refresh,
            badgeMode: badge,
            isPopoverVisible: visible,
            isUserAway: away
        ))
    }

    func testVisiblePopoverUsesSelectedInterval() {
        XCTAssertEqual(interval(.s1, visible: true), .seconds(1))
        XCTAssertEqual(interval(.s3, badge: .hidden, visible: true), .seconds(3))
    }

    func testHiddenPopoverWithBadgeSlowsDown() {
        XCTAssertEqual(interval(.s1), ScanCadence.backgroundInterval)
        XCTAssertEqual(interval(.s3, badge: .dot), ScanCadence.backgroundInterval)
    }

    func testBackgroundNeverScansFasterThanSelected() {
        let slowSelection = RefreshInterval.s10
        let result = interval(slowSelection)
        XCTAssertEqual(result, max(.seconds(10), ScanCadence.backgroundInterval))
    }

    func testNothingVisibleMeansNoScanning() {
        XCTAssertNil(interval(.s1, badge: .hidden))
    }

    func testManualAndAwayNeverScan() {
        XCTAssertNil(interval(.manual, visible: true))
        XCTAssertNil(interval(.s1, visible: true, away: true))
    }
}
