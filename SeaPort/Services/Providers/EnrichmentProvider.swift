import Foundation

/// A single source of enrichment metadata. Providers run in parallel per
/// port via `EnrichmentCoordinator` and return only the fields they can
/// populate.
public protocol EnrichmentProvider: Sendable {
    func enrich(_ port: PortInfo) async -> Enrichment
}
