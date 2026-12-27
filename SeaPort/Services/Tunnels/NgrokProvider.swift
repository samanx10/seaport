import Foundation

/// Runs `ngrok http <port>` and reads the public URL from ngrok's local
/// inspector API. The free tier needs a one-time authtoken; a missing one
/// fails the tunnel with `TunnelFailure.needsAuthtoken`.
public final class NgrokProvider: TunnelProvider, AuthtokenConfiguring {

    public let id = TunnelProviderID.ngrok
    public let displayName = "ngrok"

    static let executable = "ngrok"
    private let processes = TunnelProcesses()

    public init() {}

    public var isInstalled: Bool {
        TunnelBinary.path(named: Self.executable) != nil
    }

    public func installHint() -> InstallHint {
        InstallHint(command: "brew install ngrok")
    }

    public func start(port: UInt16) -> TunnelURLStream {
        processes.launch(
            Self.executable,
            arguments: ["http", "\(port)", "--log=stdout", "--log-format=logfmt"],
            port: port,
            parseLine: { line in
                if Self.indicatesAuthFailure(line) { throw TunnelFailure.needsAuthtoken }
                return nil
            },
            // ngrok buffers its log when piped, so URLs in it can arrive
            // late or never. The inspector API is the reliable source.
            lookUpURL: { await Self.pollForPublicURL(localPort: port) }
        )
    }

    public func stop(port: UInt16) {
        processes.terminate(port: port)
    }

    /// Runs `ngrok config add-authtoken <token>`.
    public func saveAuthtoken(_ token: String) async throws {
        guard let binary = TunnelBinary.path(named: Self.executable) else { throw Failure.notInstalled }
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw Failure.emptyToken }

        let result = try await Subprocess.run(
            path: binary,
            arguments: ["config", "add-authtoken", trimmed],
            timeout: 10
        )
        guard result.exitCode == 0 else {
            let details = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            throw Failure.saveFailed(details.isEmpty ? "exit \(result.exitCode)" : details)
        }
    }

    // MARK: - Inspector API

    /// Polls `127.0.0.1:4040/api/tunnels` until ngrok publishes a tunnel for
    /// `localPort`, or returns `nil` once `deadline` passes.
    static func pollForPublicURL(
        localPort: UInt16,
        deadline: TimeInterval = 15,
        pollInterval: Duration = .milliseconds(300)
    ) async -> URL? {
        guard let apiURL = URL(string: "http://127.0.0.1:4040/api/tunnels") else {
            return nil
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 1
        configuration.timeoutIntervalForResource = 2
        configuration.waitsForConnectivity = false
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let cutoff = Date().addingTimeInterval(deadline)
        while !Task.isCancelled, Date() < cutoff {
            try? await Task.sleep(for: pollInterval)
            guard !Task.isCancelled, Date() < cutoff else { return nil }
            // Connection errors just mean the API isn't up yet.
            if let data = try? await session.data(from: apiURL).0,
               let url = parsePublicURL(from: data, localPort: localPort) {
                return url
            }
        }
        return nil
    }

    /// Returns the HTTPS public URL whose `config.addr` matches `localPort`.
    static func parsePublicURL(from data: Data, localPort: UInt16) -> URL? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tunnels = json["tunnels"] as? [[String: Any]]
        else { return nil }

        for tunnel in tunnels {
            guard let publicURL = tunnel["public_url"] as? String,
                  publicURL.hasPrefix("https://")
            else { continue }
            let config = tunnel["config"] as? [String: Any]
            let addr = (config?["addr"] as? String) ?? ""
            // ngrok writes addr as "http://localhost:3000" or just "3000".
            if addr.hasSuffix(":\(localPort)") || addr == "\(localPort)" {
                return URL(string: publicURL)
            }
        }
        return nil
    }

    static func indicatesAuthFailure(_ line: String) -> Bool {
        let lower = line.lowercased()
        return lower.contains("err_ngrok_4018")
            || lower.contains("authentication failed")
            || (lower.contains("authtoken") && lower.contains("required"))
    }

    public enum Failure: Error, LocalizedError {
        case notInstalled
        case emptyToken
        case saveFailed(String)

        public var errorDescription: String? {
            switch self {
            case .notInstalled:
                return "ngrok is not installed."
            case .emptyToken:
                return "Token is empty."
            case .saveFailed(let detail):
                return "Couldn't save authtoken: \(detail)"
            }
        }
    }
}
