import SwiftUI

struct EmptyStateView: View {
    @Bindable var store: PortStore

    var body: some View {
        VStack(spacing: 10) {
            if store.scanFailed {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(Theme.warning)
                Text("Unable to scan ports").font(.headline)
                refreshButton
            } else if store.ports.isEmpty && store.lastRefreshAt == nil && store.settings.refreshInterval.isAutomatic {
                ProgressView().controlSize(.small)
                Text("Scanning for listening ports…")
            } else if !store.searchText.isEmpty {
                Image(systemName: "magnifyingglass")
                Text("No matching ports").font(.headline)
                Button("Clear search") { store.searchText = "" }
            } else if !store.ports.isEmpty {
                Image(systemName: "line.3.horizontal.decrease.circle")
                Text("All ports are hidden by filters").font(.headline)
                Text("Review your port range and exclusions in Settings.")
                    .foregroundStyle(Theme.secondaryText)
            } else {
                Image(systemName: "network")
                Text(store.lastRefreshAt == nil ? "Manual scanning" : "No listening ports")
                    .font(.headline)
                refreshButton
            }
        }
        .multilineTextAlignment(.center)
        .imageScale(.large)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var refreshButton: some View {
        Button("Scan now") {
            Task { await store.refreshNow() }
        }
    }
}
