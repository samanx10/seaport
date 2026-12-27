import Foundation
import Observation

/// Per-port tunnel state, observable from SwiftUI. Owns the stream
/// subscriptions and delegates all shell-outs to providers.
@MainActor @Observable
public final class TunnelStore {

    public private(set) var tunnels: [UInt16: ActiveTunnel] = [:]
    private var installedProviders: Set<TunnelProviderID> = []

    @ObservationIgnored private var tasks: [UInt16: Task<Void, Never>] = [:]
    private let providers: [any TunnelProvider]
    private let settings: SettingsStore

    public init(
        providers: [any TunnelProvider] = TunnelRegistry.makeProviders(),
        settings: SettingsStore
    ) {
        self.providers = providers
        self.settings = settings
    }

    // MARK: - Provider selection

    /// The provider picked in Settings. `.auto` prefers the first installed
    /// one and falls back to the first registered so an install hint can
    /// render. `nil` only when no providers are registered.
    public var activeProvider: (any TunnelProvider)? {
        if let id = settings.tunnelProvider.providerID {
            return provider(id)
        }
        return providers.first { installedProviders.contains($0.id) } ?? providers.first
    }

    public var isActiveProviderInstalled: Bool {
        activeProvider.map { installedProviders.contains($0.id) } ?? false
    }

    /// Re-checks every provider's binary, e.g. after the user installs one.
    public func refreshInstallState() async {
        let installed = Set(providers.filter { $0.isInstalled }.map { $0.id })
        if installed != installedProviders { installedProviders = installed }
    }

    // MARK: - Lifecycle per port

    public func start(port: UInt16) {
        guard tunnels[port] == nil,
              let provider = activeProvider,
              installedProviders.contains(provider.id) else { return }

        tunnels[port] = ActiveTunnel(status: .starting, providerID: provider.id)
        let urls = provider.start(port: port)
        tasks[port] = Task { [weak self] in
            do {
                for try await url in urls {
                    guard !Task.isCancelled else { return }
                    self?.update(port: port, to: .running(url))
                }
            } catch {
                guard !Task.isCancelled else { return }
                self?.update(port: port, to: .failed(Self.failure(from: error)))
            }
        }
    }

    public func stop(port: UInt16) {
        guard let tunnel = tunnels.removeValue(forKey: port) else { return }
        tasks.removeValue(forKey: port)?.cancel()
        provider(tunnel.providerID)?.stop(port: port)
    }

    public func toggle(port: UInt16) {
        if tunnels[port] == nil {
            start(port: port)
        } else {
            stop(port: port)
        }
    }

    /// Stops tunnels whose ports disappeared from the live list.
    public func prune(livePorts: Set<UInt16>) {
        for port in tunnels.keys where !livePorts.contains(port) {
            stop(port: port)
        }
    }

    var hasPendingWork: Bool { !tunnels.isEmpty }

    func stopAll() async {
        for port in Array(tunnels.keys) { stop(port: port) }
    }

    /// Saves the ngrok authtoken and retries `port` if it failed for lack
    /// of one. Returns a user-facing error message, or `nil` on success.
    public func saveNgrokAuthtoken(_ token: String, retryPort port: UInt16?) async -> String? {
        guard let configurer = provider(.ngrok) as? any AuthtokenConfiguring else {
            return "ngrok provider not registered"
        }
        do {
            try await configurer.saveAuthtoken(token)
        } catch {
            return Self.message(for: error)
        }
        if let port, tunnels[port]?.status == .failed(.needsAuthtoken) {
            stop(port: port)
            start(port: port)
        }
        return nil
    }

    // MARK: - Helpers

    private func provider(_ id: TunnelProviderID) -> (any TunnelProvider)? {
        providers.first { $0.id == id }
    }

    /// Writes only on real changes: every row observes `tunnels`.
    private func update(port: UInt16, to status: TunnelStatus) {
        guard let current = tunnels[port], current.status != status else { return }
        tunnels[port] = ActiveTunnel(status: status, providerID: current.providerID)
    }

    private static func failure(from error: Error) -> TunnelFailure {
        (error as? TunnelFailure) ?? .error(message(for: error))
    }

    private static func message(for error: Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? String(describing: error)
    }
}

// MARK: - Public state types

public struct ActiveTunnel: Equatable, Sendable {
    public let status: TunnelStatus
    public let providerID: TunnelProviderID
}

public enum TunnelStatus: Equatable, Sendable {
    case starting
    case running(URL)
    case failed(TunnelFailure)
}

private extension TunnelProviderChoice {
    var providerID: TunnelProviderID? {
        switch self {
        case .auto: return nil
        case .cloudflared: return .cloudflared
        case .ngrok: return .ngrok
        }
    }
}
