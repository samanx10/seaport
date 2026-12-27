import SwiftUI

/// Scrollable port list in either grouped sections or one flat list.
struct PortListView: View {
    let store: PortStore
    @Environment(TunnelStore.self) private var tunnelStore
    @Environment(PopoverState.self) private var popoverState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let ports = store.filteredPorts
        Group {
            if ports.isEmpty {
                EmptyStateView(store: store)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        switch store.settings.viewMode {
                        case .sections: sections
                        case .list: flatList(ports)
                        }
                    }
                }
            }
        }
        .onChange(of: store.searchText) { popoverState.collapsedSearchSections.removeAll() }
    }

    private var sections: some View {
        let collapsed = collapsedSections
        return ForEach(store.sectionedPorts) { section in
            PortSectionView(
                title: section.displayTitle,
                count: section.ports.count,
                isPinned: section.isPinned,
                isCollapsed: collapsed.contains(section.id),
                toggleCollapse: { toggleSection(section.id) },
                ports: section.ports,
                row: row
            )
        }
    }

    private func flatList(_ ports: [PortInfo]) -> some View {
        ForEach(ports) { port in
            row(port)
            if port.id != ports.last?.id { RowSeparator() }
        }
    }

    /// Search keeps its own collapse state so clearing it restores the normal layout.
    private var collapsedSections: Set<String> {
        store.searchText.isEmpty ? popoverState.collapsedSections : popoverState.collapsedSearchSections
    }

    private func toggleSection(_ id: String) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
            if store.searchText.isEmpty {
                popoverState.collapsedSections.formSymmetricDifference([id])
            } else {
                popoverState.collapsedSearchSections.formSymmetricDifference([id])
            }
        }
    }

    private func row(_ port: PortInfo) -> some View {
        PortRow(
            port: port,
            lanURL: store.lanAddress.map { "http://\($0):\(port.port)" },
            rowDisplay: store.settings.rowDisplay,
            onOpen: { store.openInBrowser(port: port.port) },
            onCopy: { store.copyAddress(port: port.port) },
            onKill: { Task { await store.kill(pid: port.pid) } },
            onRevealInFinder: {
                if let directory = port.enrichment?.workingDirectory {
                    store.revealInFinder(path: directory)
                }
            },
            onCopyString: { store.copyToClipboard($0) },
            onTunnelMissing: showTunnelInstallHint,
            onTunnelReady: { url in
                store.copyToClipboard(
                    url.absoluteString,
                    confirmation: String(localized: "tunnel.readyCopied \(url.absoluteString)")
                )
            }
        )
    }

    private func showTunnelInstallHint() {
        guard let provider = tunnelStore.activeProvider else { return }
        store.copyToClipboard(
            provider.installHint().command,
            confirmation: String(localized: "tunnel.installHintCopied \(provider.displayName)")
        )
    }
}

struct RowSeparator: View {
    var body: some View {
        Rectangle()
            .fill(Theme.line)
            .frame(height: 1)
            .padding(.leading, 14)
    }
}
