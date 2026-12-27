import Foundation

/// Runs the independent providers in parallel for one port. PortStore
/// retains the result and owns the lifetime of the request.
public struct EnrichmentCoordinator: Sendable {

    private let providers: [any EnrichmentProvider]

    /// When providers disagree, later ones in `providers` win.
    public init(providers: [any EnrichmentProvider]) {
        self.providers = providers
    }

    public func enrich(_ port: PortInfo) async -> Enrichment {
        let partials = await withTaskGroup(of: (Int, Enrichment).self) { group in
            for (index, provider) in providers.enumerated() {
                _ = group.addTaskUnlessCancelled { (index, await provider.enrich(port)) }
            }
            var results = [Enrichment?](repeating: nil, count: providers.count)
            for await (index, partial) in group {
                results[index] = partial
            }
            return results
        }
        // Merging in declaration order, not completion order, keeps the
        // result deterministic.
        var merged = Enrichment()
        for partial in partials.compactMap({ $0 }) {
            merged.merge(partial)
        }
        merged.category = CategoryClassifier.classify(
            processName: port.processName,
            executablePath: merged.commandPath,
            framework: merged.framework
        )
        return merged
    }
}
