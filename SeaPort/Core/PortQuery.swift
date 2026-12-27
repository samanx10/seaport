import Foundation

public enum SortMode: String, CaseIterable, Sendable {
    case portAscending
    case portDescending
    case processName
    case firstSeenDescending
}

/// One section in the popover's sections view: a pinned `PortGroup` or an
/// auto-classified `ProcessCategory`.
public enum PortSection: Identifiable, Sendable {
    case group(group: PortGroup, ports: [PortInfo])
    case category(category: ProcessCategory, ports: [PortInfo])

    public var id: String {
        switch self {
        case .group(let group, _):       return "group-\(group.id.uuidString)"
        case .category(let category, _): return "cat-\(category.rawValue)"
        }
    }

    public var ports: [PortInfo] {
        switch self {
        case .group(_, let ports), .category(_, let ports): return ports
        }
    }

    public var isPinned: Bool {
        if case .group = self { return true }
        return false
    }

    /// The user's group name, or the category's raw value for localization lookup.
    public var titleKey: String {
        switch self {
        case .group(let group, _):       return group.name
        case .category(let category, _): return category.rawValue
        }
    }
}

/// Everything that decides which ports the popover shows and in what order.
/// A value type so callers can cache results by comparing queries.
public struct PortQuery: Equatable, Sendable {
    public var minPort: UInt16
    public var maxPort: UInt16
    public var blockedProcessNames: Set<String>
    public var showsOnlyRealServers: Bool
    public var pinnedGroups: [PortGroup]
    public var searchText: String
    public var sortMode: SortMode

    public init(
        minPort: UInt16 = 0,
        maxPort: UInt16 = .max,
        blockedProcessNames: [String] = [],
        showsOnlyRealServers: Bool = false,
        pinnedGroups: [PortGroup] = [],
        searchText: String = "",
        sortMode: SortMode = .portAscending
    ) {
        self.minPort = minPort
        self.maxPort = maxPort
        self.blockedProcessNames = Set(blockedProcessNames.map { $0.lowercased() })
        self.showsOnlyRealServers = showsOnlyRealServers
        self.pinnedGroups = pinnedGroups
        self.searchText = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self.sortMode = sortMode
    }

    /// Order: blocklist, port range and server filter (pinned groups override
    /// both), search, then sort.
    public func apply(to ports: [PortInfo]) -> [PortInfo] {
        ports.filter(isVisible).sorted(by: sortMode.areInIncreasingOrder)
    }

    /// Groups already-filtered ports. Each port lands in exactly one section:
    /// its best pinned group, otherwise its category.
    public func sections(for ports: [PortInfo]) -> [PortSection] {
        var groupBuckets: [UUID: [PortInfo]] = [:]
        var categoryBuckets: [ProcessCategory: [PortInfo]] = [:]
        for port in ports {
            if let group = Self.bestGroup(for: port, candidates: pinnedGroups) {
                groupBuckets[group.id, default: []].append(port)
            } else {
                categoryBuckets[port.enrichment?.category ?? .unknown, default: []].append(port)
            }
        }
        let groupSections = pinnedGroups.compactMap { group in
            groupBuckets[group.id].map { PortSection.group(group: group, ports: $0) }
        }
        let categorySections = ProcessCategory.allCases.compactMap { category in
            categoryBuckets[category].map { PortSection.category(category: category, ports: $0) }
        }
        return groupSections + categorySections
    }

    /// When several groups claim a port (e.g. Next.js and React both list 3000),
    /// the group matching the detected framework wins, then user order.
    static func bestGroup(for port: PortInfo, candidates: [PortGroup]) -> PortGroup? {
        let expectedPresetID = port.enrichment?.framework.flatMap(PresetGroups.presetID(for:))
        var firstMatch: PortGroup?
        for group in candidates where group.contains(port.port) {
            if let expectedPresetID, group.presetId == expectedPresetID { return group }
            if firstMatch == nil { firstMatch = group }
        }
        return firstMatch
    }

    private func isVisible(_ port: PortInfo) -> Bool {
        guard !blockedProcessNames.contains(port.processName.lowercased()) else { return false }
        let inRange = port.port >= minPort && port.port <= maxPort
        // Unenriched ports pass so rows don't blink out once classification lands.
        let passesServerFilter = !showsOnlyRealServers || port.enrichment?.category?.isRealServer != false
        if !(inRange && passesServerFilter), !pinnedGroups.contains(where: { $0.contains(port.port) }) {
            return false
        }
        return matchesSearch(port)
    }

    private func matchesSearch(_ port: PortInfo) -> Bool {
        guard !searchText.isEmpty else { return true }
        let query = searchText
        if String(port.port).contains(query) || String(port.pid).contains(query) { return true }
        if port.processName.lowercased().contains(query) { return true }
        if port.enrichment?.framework?.rowLabel?.contains(query) == true { return true }
        return port.enrichment?.projectName?.lowercased().contains(query) == true
    }
}

private extension SortMode {
    func areInIncreasingOrder(_ lhs: PortInfo, _ rhs: PortInfo) -> Bool {
        switch self {
        case .portAscending:       return lhs.port < rhs.port
        case .portDescending:      return lhs.port > rhs.port
        case .processName:         return lhs.processName.localizedCaseInsensitiveCompare(rhs.processName) == .orderedAscending
        case .firstSeenDescending: return lhs.firstSeenAt > rhs.firstSeenAt
        }
    }
}
