import Foundation

/// Abstraction over the mechanism used to enumerate listening ports.
public protocol PortSource: Sendable {
    /// Return the current set of listening ports, one per pid+port. Each call
    /// is independent. `firstSeenAt` is "now"; `PortScanner` replaces it with
    /// the preserved timestamp for ports it has seen before.
    func snapshot() async throws -> [PortInfo]
}
