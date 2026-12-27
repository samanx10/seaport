import Foundation

/// Runs `cloudflared tunnel --url http://localhost:PORT` and scrapes its
/// log for the public `*.trycloudflare.com` URL.
public final class CloudflaredProvider: TunnelProvider {

    public let id = TunnelProviderID.cloudflared
    public let displayName = "Cloudflare Tunnel"

    static let executable = "cloudflared"
    private let processes = TunnelProcesses()

    public init() {}

    public var isInstalled: Bool {
        TunnelBinary.path(named: Self.executable) != nil
    }

    public func installHint() -> InstallHint {
        InstallHint(command: "brew install cloudflared")
    }

    public func start(port: UInt16) -> TunnelURLStream {
        processes.launch(
            Self.executable,
            arguments: ["tunnel", "--url", "http://localhost:\(port)", "--no-autoupdate"],
            port: port,
            parseLine: { Self.extractURL(from: $0) }
        )
    }

    public func stop(port: UInt16) {
        processes.terminate(port: port)
    }

    /// cloudflared prints something like:
    ///
    ///     2024-01-15T10:23:45Z INF |  https://foo-bar-baz.trycloudflare.com
    static func extractURL(from line: String) -> URL? {
        let pattern = #"https://[a-zA-Z0-9-]+\.trycloudflare\.com"#
        guard let range = line.range(of: pattern, options: .regularExpression) else {
            return nil
        }
        return URL(string: String(line[range]))
    }
}
