import SwiftUI

struct PopoverHeader: View {
    let store: PortStore

    var body: some View {
        HStack(spacing: 10) {
            HarborMark(size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text("Seaport")
                    .font(.system(size: 16, weight: .semibold))
                Text("popover.header.title")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            ScanStatusLabel(store: store)
                .font(.system(size: 11))
                .monospacedDigit()
                .foregroundStyle(Theme.secondaryText)
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 12)
    }
}

/// Isolated so the once-a-second elapsed-time tick re-renders only this label.
private struct ScanStatusLabel: View {
    let store: PortStore

    var body: some View {
        let count = store.filteredPorts.count
        if store.scanFailed {
            Text(store.ports.isEmpty ? "No results" : "Showing previous results")
                .foregroundStyle(Theme.warning)
        } else if let lastScan = store.lastRefreshAt {
            TimelineView(.periodic(from: lastScan, by: 1)) { context in
                Text(verbatim: "\(Self.portCount(count)) · scanned \(Self.age(since: lastScan, now: context.date))")
            }
        } else if !store.ports.isEmpty {
            Text(verbatim: Self.portCount(count))
        } else {
            Text(store.settings.refreshInterval.isAutomatic ? "Scanning…" : "Press ⌘R to scan")
        }
    }

    private static func portCount(_ count: Int) -> String {
        "\(count) \(count == 1 ? "port" : "ports")"
    }

    private static func age(since date: Date, now: Date) -> String {
        let elapsed = max(0, now.timeIntervalSince(date))
        if elapsed < 1 { return "just now" }
        if elapsed < 60 { return "\(Int(elapsed))s ago" }
        return "\(Int(elapsed / 60))m ago"
    }
}
