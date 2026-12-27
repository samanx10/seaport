import Foundation

/// Inclusive port range. Codable for persistence in UserDefaults.
public struct PortRange: Codable, Hashable, Sendable {
    public var min: UInt16
    public var max: UInt16

    public init(min: UInt16, max: UInt16) {
        self.min = Swift.min(min, max)
        self.max = Swift.max(min, max)
    }

    public func contains(_ port: UInt16) -> Bool {
        port >= min && port <= max
    }
}

/// A user-pinned collection of ports shown as its own section at the top of
/// the popover. A port in a group is not repeated under its category.
public struct PortGroup: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var ports: [UInt16]
    public var ranges: [PortRange]
    /// Set when the group came from `PresetGroups.all`, so the preset toggle
    /// can find it again across launches.
    public var presetId: String?

    public init(
        id: UUID = UUID(),
        name: String,
        ports: [UInt16] = [],
        ranges: [PortRange] = [],
        presetId: String? = nil
    ) {
        self.id = id
        self.name = name
        self.ports = ports
        self.ranges = ranges
        self.presetId = presetId
    }

    public func contains(_ port: UInt16) -> Bool {
        ports.contains(port) || ranges.contains { $0.contains(port) }
    }

    public var portListDescription: String {
        PortList.describe(ports: ports, ranges: ranges)
    }
}

/// Parses and formats the user-facing port list syntax: `3000, 5173 8000-8999`.
public enum PortList {
    public struct Parsed: Equatable, Sendable {
        public let ports: [UInt16]
        public let ranges: [PortRange]
    }

    /// Returns nil for empty input or any invalid token.
    public static func parse(_ input: String) -> Parsed? {
        let tokens = input.split { $0.isWhitespace || $0 == "," || $0 == ";" }
        guard !tokens.isEmpty else { return nil }
        var ports: [UInt16] = []
        var ranges: [PortRange] = []
        for token in tokens {
            let bounds = token.split(omittingEmptySubsequences: false) { $0 == "-" || $0 == "–" }
            guard let low = UInt16(bounds[0]), low > 0 else { return nil }
            if bounds.count == 1 {
                ports.append(low)
            } else if bounds.count == 2, let high = UInt16(bounds[1]), high >= low {
                ranges.append(PortRange(min: low, max: high))
            } else {
                return nil
            }
        }
        return Parsed(ports: ports, ranges: ranges)
    }

    public static func describe(ports: [UInt16], ranges: [PortRange]) -> String {
        let parts = ports.map(String.init) + ranges.map { "\($0.min)-\($0.max)" }
        return parts.isEmpty ? "-" : parts.joined(separator: ", ")
    }
}
