import SwiftUI

struct PopoverHeader: View {
    let store: PortStore

    private var count: String {
        let matches = store.filteredPorts.count
        if !store.searchText.isEmpty && matches != store.ports.count {
            return String(localized: "\(matches) of \(store.ports.count)")
        }
        return String(matches)
    }

    var body: some View {
        HStack(spacing: 8) {
            Text("Listening ports")
                .font(.system(size: 17, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            if store.lastRefreshAt != nil || !store.ports.isEmpty {
                Text(verbatim: count)
                    .font(.system(size: 13, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            Button {
                Task { await store.refreshNow() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .keyboardShortcut("r", modifiers: .command)
            .help("popover.refreshNow")
            .accessibilityLabel(Text("popover.refreshNow"))
            .hoverFeedback()

            Button {
                NSApp.sendAction(#selector(AppDelegate.openSettings(_:)), to: nil, from: nil)
            } label: {
                Image(systemName: "gearshape")
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .keyboardShortcut(",", modifiers: .command)
            .help("menu.preferences")
            .accessibilityLabel(Text("menu.preferences"))
            .hoverFeedback()
        }
        .buttonStyle(.plain)
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }
}
