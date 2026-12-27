import Foundation

/// Decides how often to scan. Full speed only while someone is looking at the
/// list. A visible menu bar badge gets a slow background cadence, and nothing
/// on screen means no scanning at all.
enum ScanCadence {
    static let backgroundInterval: Duration = .seconds(15)

    struct Inputs: Equatable {
        var refreshInterval: RefreshInterval
        var badgeMode: BadgeMode
        var isPopoverVisible = false
        var isUserAway = false
    }

    static func interval(for inputs: Inputs) -> Duration? {
        guard let selected = inputs.refreshInterval.duration, !inputs.isUserAway else { return nil }
        if inputs.isPopoverVisible { return selected }
        guard inputs.badgeMode != .hidden else { return nil }
        return max(selected, backgroundInterval)
    }
}
