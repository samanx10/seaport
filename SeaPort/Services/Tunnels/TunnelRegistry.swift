import Foundation

public enum TunnelRegistry {
    /// Returns new instances on each call because providers own their
    /// running processes. Order sets the `.auto` preference.
    public static func makeProviders() -> [any TunnelProvider] {
        [CloudflaredProvider(), NgrokProvider()]
    }
}
