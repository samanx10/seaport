import SwiftUI

struct InspectPanel: View {
    let port: PortInfo
    let lanURL: String?
    let onRevealInFinder: () -> Void
    let onCopy: (String) -> Void

    @Environment(TunnelStore.self) private var tunnelStore

    // Inline ngrok-authtoken setup state. Activates when a tunnel
    // start fails with the missing-authtoken signal.
    @State private var authtokenInput: String = ""
    @State private var savingAuthtoken: Bool = false
    @State private var authtokenError: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let cwd = port.enrichment?.workingDirectory {
                pathRow(
                    label: "inspect.directory",
                    value: cwd,
                    trailing: {
                        iconButton(
                            systemName: "folder",
                            help: "inspect.revealInFinder",
                            action: onRevealInFinder
                        )
                    }
                )
            }
            if let cmd = port.enrichment?.commandPath {
                pathRow(
                    label: "inspect.executable",
                    value: cmd,
                    trailing: { EmptyView() }
                )
            }
            if let count = port.enrichment?.openFileCount {
                labelValue(label: "inspect.files", value: String(localized: "inspect.filesOpen \(count)"))
            }
            if let status = port.enrichment?.httpStatus {
                let latencySuffix = port.enrichment?.httpLatencyMs
                    .map { " · \($0)ms" } ?? ""
                labelValue(
                    label: "inspect.http",
                    value: "\(status)\(latencySuffix)",
                    valueColor: httpStatusColor(status)
                )
            }
            labelValue(label: "inspect.user", value: port.user)
            labelValue(label: "inspect.protocol", value: protocolLabel)
            labelValue(label: "inspect.process", value: "\(port.processName) · PID \(port.pid)")
            Divider().padding(.vertical, 2)
            tunnelSection
            if let lanURL {
                Divider().padding(.vertical, 2)
                lanSection(url: lanURL)
            }
        }
        .padding(12)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Theme.separator, lineWidth: 1)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
    }

    // MARK: - Tunnel section

    @ViewBuilder
    private var tunnelSection: some View {
        let tunnel = tunnelStore.tunnels[port.port]

        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Share publicly")
                    .font(.callout)
                    .foregroundStyle(Theme.secondaryText)

                if let tunnel {
                    tunnelStatusView(tunnel)
                } else if tunnelStore.isActiveProviderInstalled {
                    Button {
                        tunnelStore.start(port: port.port)
                    } label: {
                        Label((tunnelStore.activeProvider?.id ?? .cloudflared).startLabel, systemImage: "point.3.connected.trianglepath.dotted")
                            .font(.callout)
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.tint)
                    .hoverFeedback(outset: 2)
                } else {
                    notInstalledView
                }
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private func tunnelStatusView(_ tunnel: ActiveTunnel) -> some View {
        switch tunnel.status {
        case .starting:
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                Text("Starting tunnel…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                stopButton
            }
        case .running(let url):
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Theme.accent)
                        .frame(width: 6, height: 6)
                    Text(url.absoluteString)
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(url.absoluteString)
                }
                HStack(spacing: 8) {
                    Button {
                        BrowserService.open(url: url)
                    } label: {
                        Label("tunnel.open", systemImage: "arrow.up.right.square")
                            .font(.callout)
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .hoverFeedback(outset: 2)

                    Button {
                        onCopy(url.absoluteString)
                    } label: {
                        Label("tunnel.copyUrl", systemImage: "doc.on.doc")
                            .font(.callout)
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .hoverFeedback(outset: 2)

                    ShareLink(item: url) {
                        Label("tunnel.share", systemImage: "square.and.arrow.up")
                            .font(.callout)
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .hoverFeedback(outset: 2)

                    Spacer(minLength: 0)
                    stopButton
                }
            }
        case .failed(.needsAuthtoken):
            ngrokAuthSetup
        case .failed(let failure):
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.circle")
                    .foregroundStyle(Theme.danger)
                Text(failure.message)
                    .font(.caption)
                    .foregroundStyle(Theme.danger)
                    .lineLimit(2)
                Spacer()
                dismissButton
            }
        }
    }

    // MARK: - ngrok auth setup (inline flow)

    private var ngrokAuthSetup: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "key.fill")
                    .font(.callout)
                    .foregroundStyle(.tint)
                Text("tunnel.ngrokAuth.title")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.primaryText)
                Spacer()
                dismissButton
            }

            Text("tunnel.ngrokAuth.body")
                .font(.callout)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                if let url = URL(string: "https://dashboard.ngrok.com/get-started/your-authtoken") {
                    BrowserService.open(url: url)
                }
            } label: {
                Label("tunnel.ngrokAuth.openDashboard", systemImage: "arrow.up.right.square")
                    .font(.callout)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.tint)
            .hoverFeedback(outset: 2)

            HStack(spacing: 6) {
                SecureField(
                    String(localized: "tunnel.ngrokAuth.placeholder"),
                    text: $authtokenInput
                )
                .textFieldStyle(.roundedBorder)
                .font(.callout.monospaced())
                .hoverFeedback(.outline)
                .disabled(savingAuthtoken)
                .onSubmit { submitAuthtoken() }

                Button {
                    submitAuthtoken()
                } label: {
                    if savingAuthtoken {
                        ProgressView().controlSize(.mini)
                    } else {
                        Text("tunnel.ngrokAuth.save")
                            .font(.callout)
                    }
                }
                .hoverFeedback(.outline)
                .disabled(savingAuthtoken
                          || authtokenInput.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            if let err = authtokenError {
                Text(err)
                    .font(.callout)
                    .foregroundStyle(Theme.danger)
                    .lineLimit(2)
            }
        }
    }

    private func submitAuthtoken() {
        let token = authtokenInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty, !savingAuthtoken else { return }
        savingAuthtoken = true
        authtokenError = nil

        Task {
            let error = await tunnelStore.saveNgrokAuthtoken(token, retryPort: port.port)
            savingAuthtoken = false
            if let error {
                authtokenError = error
            } else {
                authtokenInput = ""
            }
        }
    }

    private var stopButton: some View {
        Button {
            tunnelStore.stop(port: port.port)
        } label: {
            Label("Stop", systemImage: "stop.circle")
                .font(.callout)
        }
        .buttonStyle(.borderless)
        .foregroundStyle(Theme.danger)
        .hoverFeedback(outset: 2)
    }

    private var dismissButton: some View {
        Button {
            tunnelStore.stop(port: port.port)
        } label: {
            Image(systemName: "xmark")
                .font(.callout)
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .hoverFeedback(outset: 2)
        .help("Dismiss")
        .accessibilityLabel("Dismiss error")
    }

    private var notInstalledView: some View {
        let provider = tunnelStore.activeProvider
        return VStack(alignment: .leading, spacing: 4) {
            Text((provider?.id ?? .cloudflared).notInstalledLabel)
                .font(.caption)
                .foregroundStyle(.secondary)
            if let hint = provider?.installHint() {
                HStack(spacing: 6) {
                    Text(hint.command)
                        .font(.callout.monospaced())
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Theme.fill)
                        .cornerRadius(3)
                    Button {
                        onCopy(hint.command)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.callout)
                    }
                    .buttonStyle(.borderless)
                    .hoverFeedback(outset: 2)
                    .help("Copy install command")
                    .accessibilityLabel("Copy install command")
                    Button {
                        Task { await tunnelStore.refreshInstallState() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.callout)
                    }
                    .buttonStyle(.borderless)
                    .hoverFeedback(outset: 2)
                    .help("Re-check install")
                    .accessibilityLabel("Re-check install")
                }
            }
        }
    }

    // MARK: - LAN section

    @ViewBuilder
    private func lanSection(url: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Test on phone")
                    .font(.callout)
                    .foregroundStyle(Theme.secondaryText)
                Text(url)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(url)
                Button {
                    onCopy(url)
                } label: {
                    Label("Copy URL", systemImage: "doc.on.doc")
                        .font(.callout)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .hoverFeedback(outset: 2)
            }

            Spacer(minLength: 4)

            if let qr = QRCodeService.generate(from: url, size: 90) {
                Image(nsImage: qr)
                    .resizable()
                    .interpolation(.none)
                    .frame(width: 90, height: 90)
                    .padding(4)
                    .background(Color.white)
                    .cornerRadius(8)
                    .help("Scan with your phone camera")
                    .accessibilityLabel("Local network QR code")
            }
        }
    }

    // MARK: - Row variants

    @ViewBuilder
    private func pathRow<Trailing: View>(
        label: LocalizedStringKey,
        value: String,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            labelColumn(label)
            Text(value)
                .font(.callout.monospaced())
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(value)
            Spacer(minLength: 4)
            iconButton(
                systemName: "doc.on.doc",
                help: "inspect.copy",
                action: { onCopy(value) }
            )
            trailing()
        }
    }

    @ViewBuilder
    private func labelValue(
        label: LocalizedStringKey,
        value: String,
        valueColor: Color = .primary
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            labelColumn(label)
            Text(value)
                .font(.caption)
                .foregroundStyle(valueColor)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
    }

    private func labelColumn(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(Theme.secondaryText)
            .frame(width: 76, alignment: .leading)
    }

    private func iconButton(
        systemName: String,
        help: LocalizedStringKey,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11))
                .frame(width: 20, height: 18)
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .hoverFeedback()
        .help(help)
        .accessibilityLabel(Text(help))
    }

    // MARK: - Formatting

    private var protocolLabel: String {
        switch port.protocolKind {
        case .ipv4: return "IPv4"
        case .ipv6: return "IPv6"
        case .both: return "IPv4 + IPv6"
        }
    }

    private func httpStatusColor(_ status: Int) -> Color {
        switch status {
        case 200..<300: return Theme.positive
        case 300..<400: return Theme.accent
        case 400..<500: return Theme.warning
        case 500..<600: return Theme.danger
        default: return .primary
        }
    }
}

private extension TunnelProviderID {
    var startLabel: LocalizedStringKey {
        switch self {
        case .cloudflared: return "tunnel.startCloudflare"
        case .ngrok: return "tunnel.startNgrok"
        }
    }

    var notInstalledLabel: LocalizedStringKey {
        switch self {
        case .cloudflared: return "tunnel.cloudflaredNotInstalled"
        case .ngrok: return "tunnel.ngrokNotInstalled"
        }
    }
}
