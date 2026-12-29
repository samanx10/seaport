import SwiftUI

struct PortRow: View {
    let port: PortInfo
    @Binding var expandedID: String?
    let isDuplicate: Bool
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
    private var isExpanded: Bool { expandedID == port.id }
    @State private var confirmingKill = false
    /// Only the quick share action copies the URL automatically.
    @State private var autoCopyOnReady: Bool = false

    var body: some View {
        let tunnelStatus = self.tunnelStatus
        VStack(spacing: 0) {
            mainRow(tunnelStatus: tunnelStatus)
            if isExpanded {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        primaryActions
                        Spacer(minLength: 0)
                        stopButton
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) { primaryActions }
                        stopButton.frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                .controlSize(.regular)
                .padding(.horizontal, 18)
                .padding(.bottom, 12)
                InspectPanel(
                    port: port,
                    showProcess: title != port.processName || !showsPID,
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
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: isExpanded)
        .onChange(of: port.firstSeenAt) { confirmingKill = false }
        .onChange(of: tunnelStatus) { _, newStatus in
            switch newStatus {
            case .running(let url):
                if autoCopyOnReady { onTunnelReady(url) }
                autoCopyOnReady = false
            case .failed:
                autoCopyOnReady = false
                expandedID = port.id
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

    private var primaryActions: some View {
        Group {
            Button("Open in browser", action: onOpen)
            Button("Copy address", action: onCopy)
        }
    }

    private var stopButton: some View {
        Button("Stop process", role: .destructive) { confirmingKill = true }
            .buttonStyle(.plain)
            .padding(.horizontal, 10)
            .frame(minHeight: 28)
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.secondaryText))
            .hoverFeedback(radius: 6)
    }

    private func mainRow(tunnelStatus: TunnelStatus?) -> some View {
        Button {
            expandedID = isExpanded ? nil : port.id
        } label: {
            HStack(spacing: 12) {
                Text(verbatim: String(port.port))
                    .font(.system(size: 15, weight: .semibold))
                    .monospacedDigit()
                    .frame(width: 56, alignment: .leading)
                if showIcon {
                    Image(systemName: (port.enrichment?.category ?? .unknown).symbol)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.secondaryText)
                        .frame(width: 18)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: title)
                        .font(.system(size: 14, weight: .medium))
                    Text(verbatim: metadata)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                        .truncationMode(.middle)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                switch tunnelStatus {
                case .running: TunnelBadge(label: "Public")
                case .starting: ProgressView().controlSize(.small)
                case .failed: Image(systemName: "exclamationmark.triangle").foregroundStyle(Theme.warning)
                case nil: EmptyView()
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 24, height: 32)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isExpanded ? Text("Expanded") : Text("Collapsed"))
        .accessibilityHint(Text("Inspect port details"))
        .contextMenu {
            Button("Open in browser", action: onOpen)
            Button("Copy address", action: onCopy)
            Button(Self.tunnelActionTitle(for: tunnelStatus), action: tunnelTapped)
            Divider()
            Button("Stop process", role: .destructive) { confirmingKill = true }
        }
        .onHover { isHovering = $0 }
    }

    private var title: String {
        if showProcessName { return port.processName }
        return port.enrichment?.framework?.rowLabel ?? port.enrichment?.projectName ?? port.processName
    }

    private var showsPID: Bool { isDuplicate || details.isEmpty }

    private var details: [String] {
        [port.enrichment?.projectName, port.enrichment?.framework?.rowLabel, port.processName]
            .compactMap { $0 }
            .filter { !$0.isEmpty && $0 != title }
    }

    private var metadata: String {
        if isDuplicate {
            let network = port.protocolKind == .both ? "IPv4 + IPv6" : port.protocolKind == .ipv4 ? "IPv4" : "IPv6"
            return "PID \(port.pid) · \(network)"
        }
        return showsPID ? "PID \(port.pid)" : details.joined(separator: " · ")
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

    private static func tunnelActionTitle(for status: TunnelStatus?) -> LocalizedStringKey {
        switch status {
        case .failed: return "Review tunnel error"
        case .running, .starting: return "Stop public tunnel"
        case nil: return "Share publicly through a tunnel"
        }
    }

    private func tunnelTapped() {
        switch tunnelStatus {
        case .failed:
            expandedID = port.id
        case .running, .starting:
            tunnelStore.stop(port: port.port)
        case nil:
            if tunnelStore.isActiveProviderInstalled {
                autoCopyOnReady = true
                tunnelStore.start(port: port.port)
            } else {
                expandedID = port.id
                onTunnelMissing()
            }
        }
    }
}
