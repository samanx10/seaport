import SwiftUI

struct PortRow: View {
    let port: PortInfo
    let lanURL: String?
    let rowDisplay: RowDisplay
    let onOpen: () -> Void
    let onCopy: () -> Void
    let onKill: () -> Void
    let onRevealInFinder: () -> Void
    let onCopyString: (String) -> Void
    let onTunnelMissing: () -> Void
    let onTunnelReady: (URL) -> Void

    @Environment(TunnelStore.self) private var tunnelStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovering = false
    @State private var isExpanded = false
    @State private var confirmingKill = false
    /// Set when the user starts a tunnel from the row pill. Watched
    /// by `.onChange` so we can auto-copy the public URL the moment
    /// ngrok / cloudflared finishes booting.
    @State private var autoCopyOnReady: Bool = false

    var body: some View {
        let tunnelStatus = self.tunnelStatus
        VStack(spacing: 0) {
            mainRow(tunnelStatus: tunnelStatus)
            if isExpanded {
                InspectPanel(
                    port: port,
                    lanURL: lanURL,
                    onRevealInFinder: onRevealInFinder,
                    onCopy: onCopyString
                )
            }
        }
        .background {
            // Inset, rounded highlight like a native menu item.
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isExpanded || (isEnabled && isHovering) ? Theme.highlight : .clear)
                .padding(.horizontal, 6)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.12), value: isHovering)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: isExpanded)
        .onChange(of: tunnelStatus) { _, newStatus in
            switch newStatus {
            case .running(let url):
                if autoCopyOnReady { onTunnelReady(url) }
                autoCopyOnReady = false
            case .failed:
                autoCopyOnReady = false
                isExpanded = true
            case nil:
                autoCopyOnReady = false
            case .starting:
                break
            }
        }
        .alert("Stop this process?", isPresented: $confirmingKill) {
            Button("Cancel", role: .cancel) {}
            Button("Stop process", role: .destructive, action: onKill)
        } message: {
            Text(verbatim: "Stopping \(port.processName) (PID \(port.pid)) will close port \(port.port) and any other ports this process uses.")
        }
    }

    // MARK: - Main row

    private func mainRow(tunnelStatus: TunnelStatus?) -> some View {
        HStack(spacing: 8) {
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 10) {
                    if showIcon {
                        Image(systemName: (port.enrichment?.category ?? .unknown).symbol)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.secondaryText)
                            .frame(width: 20, height: 28)
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text(verbatim: String(port.port))
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundStyle(Theme.primaryText)
                                .monospacedDigit()
                                .fixedSize()
                            if showProcessName {
                                Text(verbatim: port.processName)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Theme.primaryText)
                            }
                            switch tunnelStatus {
                            case .running: TunnelBadge(label: "Public")
                            case .starting: ProgressView().controlSize(.mini)
                            case .failed: Image(systemName: "exclamationmark.triangle").foregroundStyle(Theme.warning)
                            case nil: EmptyView()
                            }
                        }
                        Text(verbatim: metadata)
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.secondaryText)
                    }
                    .lineLimit(1)
                    .truncationMode(.middle)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Theme.tertiaryText)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isExpanded ? Text("Expanded") : Text("Collapsed"))
            .accessibilityHint(Text("Inspect port details"))

            HStack(spacing: 4) {
                Pill(
                    icon: "arrow.up.right.square",
                    title: "Open localhost in browser",
                    accent: Theme.accent,
                    action: onOpen
                )
                Pill(
                    icon: "doc.on.doc",
                    title: "Copy localhost address",
                    accent: Theme.accent,
                    action: onCopy
                )
                Pill(
                    icon: Self.tunnelIcon(for: tunnelStatus),
                    title: Self.tunnelPillTitle(for: tunnelStatus),
                    accent: Theme.positive,
                    action: tunnelTapped
                )
                Pill(
                    icon: "xmark.circle",
                    title: "row.killPid \(Int(port.pid))",
                    accent: Theme.danger,
                    action: { confirmingKill = true }
                )
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
    }

    private var metadata: String {
        var parts: [String] = []
        if let label = port.enrichment?.framework?.rowLabel {
            parts.append(label)
        } else if !showProcessName {
            parts.append(port.processName)
        }
        if let project = port.enrichment?.projectName, !project.isEmpty {
            parts.append(project)
        }
        parts.append("PID \(port.pid)")
        return parts.joined(separator: " · ")
    }

    private var showIcon: Bool {
        rowDisplay == .iconOnly || rowDisplay == .both
    }

    private var showProcessName: Bool {
        rowDisplay != .iconOnly
    }

    // MARK: - Tunnel

    private var tunnelStatus: TunnelStatus? {
        tunnelStore.tunnels[port.port]?.status
    }

    private static func tunnelIcon(for status: TunnelStatus?) -> String {
        switch status {
        case .failed: return "info.circle"
        case .running, .starting: return "stop.circle"
        case nil: return "square.and.arrow.up"
        }
    }

    private static func tunnelPillTitle(for status: TunnelStatus?) -> LocalizedStringKey {
        switch status {
        case .failed: return "Review tunnel error"
        case .running, .starting: return "Stop public tunnel"
        case nil: return "Share publicly through a tunnel"
        }
    }

    private func tunnelTapped() {
        switch tunnelStatus {
        case .failed:
            isExpanded = true
        case .running, .starting:
            tunnelStore.stop(port: port.port)
        case nil:
            if tunnelStore.isActiveProviderInstalled {
                autoCopyOnReady = true
                tunnelStore.start(port: port.port)
            } else {
                isExpanded = true
                onTunnelMissing()
            }
        }
    }
}
