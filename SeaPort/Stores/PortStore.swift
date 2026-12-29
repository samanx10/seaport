import Foundation
import Observation

/// SwiftUI-facing source of truth for listening ports. Bridges the
/// `PortScanner` actor to the main actor, keeps enrichment attached to live
/// ports, and derives the filtered list and sections the popover renders.
@MainActor @Observable
public final class PortStore {

    public private(set) var ports: [PortInfo] = [] {
        didSet { derivedCache = nil }
    }
    public private(set) var scanFailed = false
    public private(set) var lastRefreshAt: Date?
    /// LAN IPv4 for phone-testing URLs. Refreshed when the popover opens.
    public private(set) var lanAddress: String?
    public private(set) var banner: Banner?

    public var searchText = ""
    public var sortMode: SortMode = .portAscending

    public let settings: SettingsStore
    private let scanner: PortScanner
    private let processController: ProcessController

    @ObservationIgnored private var enrichmentScheduler: EnrichmentScheduler?
    @ObservationIgnored private var portIndexByID: [String: Int] = [:]
    @ObservationIgnored private var derivedCache: DerivedCache?
    @ObservationIgnored private var cadence: ScanCadence.Inputs
    @ObservationIgnored private var subscriptionTask: Task<Void, Never>?
    @ObservationIgnored private var scannerCommand: Task<Void, Never>?
    @ObservationIgnored private var session: UUID?
    @ObservationIgnored private var bannerDismissal: Task<Void, Never>?

    public init(
        scanner: PortScanner,
        settings: SettingsStore,
        processController: ProcessController = ProcessController(),
        enrichmentCoordinator: EnrichmentCoordinator? = nil
    ) {
        self.scanner = scanner
        self.settings = settings
        self.processController = processController
        self.cadence = ScanCadence.Inputs(refreshInterval: settings.refreshInterval, badgeMode: settings.badgeMode)
        if let enrichmentCoordinator {
            enrichmentScheduler = EnrichmentScheduler(
                enrich: { await enrichmentCoordinator.enrich($0) },
                deliver: { [weak self] id, firstSeenAt, enrichment in
                    self?.applyEnrichment(id: id, firstSeenAt: firstSeenAt, enrichment: enrichment)
                }
            )
        }
    }

    // MARK: - Lifecycle

    /// Subscribes to scans and follows the scan cadence. Idempotent.
    public func start() {
        guard subscriptionTask == nil else { return }
        let session = UUID()
        self.session = session
        subscriptionTask = Task { [weak self, scanner] in
            for await update in await scanner.updates() {
                guard let self, self.session == session else { return }
                self.handle(update)
            }
        }
        trackCadenceSettings(session: session)
    }

    /// Stops scanning and cancels in-flight work. Idempotent.
    public func stop() {
        let wasStarted = subscriptionTask != nil
        session = nil
        subscriptionTask?.cancel()
        subscriptionTask = nil
        enrichmentScheduler?.cancelAll()
        bannerDismissal?.cancel()
        bannerDismissal = nil
        guard wasStarted else { return }
        sendToScanner { await $0.stop() }
    }

    /// The popover drives cadence: full speed while open, slow or none while closed.
    public func setPopoverVisible(_ visible: Bool) {
        if visible {
            let address = LANAddressService.primaryIPv4()
            if lanAddress != address { lanAddress = address }
        }
        updateCadence { $0.isPopoverVisible = visible }
    }

    public func setUserAway(_ away: Bool) {
        updateCadence { $0.isUserAway = away }
    }

    /// Scans immediately without waiting for the next tick.
    public func refreshNow() async {
        await scannerCommand?.value
        await scanner.refreshNow()
    }

    // MARK: - Scan cadence

    private func trackCadenceSettings(session: UUID) {
        guard self.session == session else { return }
        let (refreshInterval, badgeMode) = withObservationTracking {
            (settings.refreshInterval, settings.badgeMode)
        } onChange: { [weak self] in
            Task { @MainActor in self?.trackCadenceSettings(session: session) }
        }
        updateCadence(force: true) {
            $0.refreshInterval = refreshInterval
            $0.badgeMode = badgeMode
        }
    }

    private func updateCadence(force: Bool = false, _ change: (inout ScanCadence.Inputs) -> Void) {
        let previous = ScanCadence.interval(for: cadence)
        change(&cadence)
        guard session != nil else { return }
        let next = ScanCadence.interval(for: cadence)
        guard force || next != previous else { return }
        let scansImmediately = force || Self.isSpeedUp(from: previous, to: next)
        sendToScanner { await $0.start(interval: next, scansImmediately: scansImmediately) }
    }

    /// Speeding up (e.g. opening the popover) wants fresh rows now; slowing down doesn't.
    private static func isSpeedUp(from previous: Duration?, to next: Duration?) -> Bool {
        guard let next else { return false }
        guard let previous else { return true }
        return next < previous
    }

    /// Scanner commands run strictly in order.
    private func sendToScanner(_ command: @escaping @Sendable (PortScanner) async -> Void) {
        let previous = scannerCommand
        scannerCommand = Task { [scanner] in
            await previous?.value
            await command(scanner)
        }
    }

    private func handle(_ update: ScanUpdate) {
        if scanFailed != update.failed { scanFailed = update.failed }
        guard !update.failed else { return }
        if let changed = update.changedPorts { receive(changed) }
        lastRefreshAt = update.completedAt
    }

    // MARK: - Ports and enrichment

    /// Applies a scan. Sources never enrich, so known enrichment is carried
    /// forward for the same port identity. Internal so tests can drive it.
    func receive(_ snapshot: [PortInfo]) {
        let merged = snapshot.map { port -> PortInfo in
            guard port.enrichment == nil,
                  let index = portIndexByID[port.id],
                  ports[index].firstSeenAt == port.firstSeenAt
            else { return port }
            var carried = port
            carried.enrichment = ports[index].enrichment
            return carried
        }
        portIndexByID = Dictionary(merged.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
        if ports != merged { ports = merged }
        enrichmentScheduler?.schedule(merged.filter { $0.enrichment == nil })
    }

    func applyEnrichment(id: String, enrichment: Enrichment) {
        guard let index = portIndexByID[id], ports[index].enrichment != enrichment else { return }
        ports[index].enrichment = enrichment
    }

    private func applyEnrichment(id: String, firstSeenAt: Date, enrichment: Enrichment) {
        guard let index = portIndexByID[id], ports[index].firstSeenAt == firstSeenAt else { return }
        applyEnrichment(id: id, enrichment: enrichment)
    }

    // MARK: - Row actions

    public func openInBrowser(port: UInt16) {
        BrowserService.openLocalhost(port: port)
    }

    public func copyAddress(port: UInt16) {
        copyToClipboard("localhost:\(port)", confirmation: String(localized: "Copied localhost:\(port)"))
    }

    public func copyToClipboard(_ text: String, confirmation: String = String(localized: "Copied to clipboard")) {
        PasteboardService.copy(text)
        showBanner(confirmation, kind: .success)
    }

    public func revealInFinder(path: String) {
        BrowserService.revealInFinder(path: path)
    }

    public func kill(port: PortInfo) async {
        await scannerCommand?.value
        guard await scanner.stillListening(port) else {
            showBanner(String(localized: "This port has changed. Select it again."), kind: .error)
            return
        }
        await kill(pid: port.pid)
    }

    public func kill(pid: Int32) async {
        switch await processController.kill(pid: pid) {
        case .ok:
            // Give the process a moment to exit, even when automatic scanning is off.
            try? await Task.sleep(for: .milliseconds(350))
            await refreshNow()
        case .requiresPrivileges:
            showBanner(String(localized: "kill.requiresPrivileges"), kind: .error)
        case .notFound:
            showBanner(String(localized: "kill.notFound"), kind: .error)
            await refreshNow()
        case .failed(let message):
            showBanner(String(localized: "kill.failed \(message)"), kind: .error)
        }
    }

    // MARK: - Banner

    public func showBanner(_ message: String, kind: BannerKind = .info) {
        banner = Banner(message: message, kind: kind)
        bannerDismissal?.cancel()
        bannerDismissal = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            self?.banner = nil
        }
    }

    // MARK: - Derived view state

    private struct DerivedCache {
        let query: PortQuery
        let ports: [PortInfo]
        var sections: [PortSection]?
    }

    /// Ports the popover shows. Cached until the rows or any filter input change.
    public var filteredPorts: [PortInfo] {
        // Read every observable input even on a cache hit so callers keep tracking them.
        let snapshot = ports
        let query = currentQuery
        if let cache = derivedCache, cache.query == query { return cache.ports }
        let filtered = query.apply(to: snapshot)
        derivedCache = DerivedCache(query: query, ports: filtered)
        return filtered
    }

    /// Pinned groups first, then categories in declaration order.
    public var sectionedPorts: [PortSection] {
        let filtered = filteredPorts
        if let sections = derivedCache?.sections { return sections }
        let sections = currentQuery.sections(for: filtered)
        derivedCache?.sections = sections
        return sections
    }

    private var currentQuery: PortQuery {
        PortQuery(
            minPort: settings.minPort,
            maxPort: settings.maxPort,
            blockedProcessNames: settings.processBlocklist,
            showsOnlyRealServers: settings.showOnlyRealServers,
            pinnedGroups: settings.portGroups,
            searchText: searchText,
            sortMode: sortMode
        )
    }
}

public struct Banner: Equatable, Sendable {
    public let message: String
    public let kind: BannerKind
}

public enum BannerKind: Sendable {
    case info
    case success
    case error
}
