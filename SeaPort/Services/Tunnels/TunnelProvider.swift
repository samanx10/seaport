import Foundation

public enum TunnelProviderID: String, Sendable {
    case cloudflared
    case ngrok
}

/// Yields the public URL once known. Finishes by throwing a `TunnelFailure`
/// when the tunnel dies. Cancelling iteration tears the tunnel down.
public typealias TunnelURLStream = AsyncThrowingStream<URL, Error>

/// A mechanism for exposing a local port publicly. Add a provider by
/// conforming to this protocol and listing it in `TunnelRegistry`.
public protocol TunnelProvider: Sendable {
    var id: TunnelProviderID { get }
    var displayName: String { get }
    var isInstalled: Bool { get }

    func installHint() -> InstallHint
    func start(port: UInt16) -> TunnelURLStream
    /// Safe to call whether or not a tunnel is running.
    func stop(port: UInt16)
}

/// Optional capability for providers that need an account token.
public protocol AuthtokenConfiguring: Sendable {
    func saveAuthtoken(_ token: String) async throws
}

public enum TunnelFailure: Error, Equatable, Sendable {
    case needsAuthtoken
    case exited(status: Int32)
    case error(String)

    public var message: String {
        switch self {
        case .needsAuthtoken:
            return "An authtoken is required to start tunnels."
        case .exited(let status):
            return "Tunnel exited (code \(status))."
        case .error(let message):
            return message
        }
    }
}

public struct InstallHint: Sendable {
    public let command: String
}
