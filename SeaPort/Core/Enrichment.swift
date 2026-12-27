import Foundation

/// Metadata that enrichment providers attach to a `PortInfo` after the
/// initial scan. Each provider fills only the fields it can.
public struct Enrichment: Codable, Hashable, Sendable {
    public var framework: FrameworkHint?
    public var projectName: String?
    public var workingDirectory: String?
    public var commandPath: String?
    public var openFileCount: Int?
    public var httpStatus: Int?
    public var httpLatencyMs: Int?
    public var category: ProcessCategory?

    public init(
        framework: FrameworkHint? = nil,
        projectName: String? = nil,
        workingDirectory: String? = nil,
        commandPath: String? = nil,
        openFileCount: Int? = nil,
        httpStatus: Int? = nil,
        httpLatencyMs: Int? = nil,
        category: ProcessCategory? = nil
    ) {
        self.framework = framework
        self.projectName = projectName
        self.workingDirectory = workingDirectory
        self.commandPath = commandPath
        self.openFileCount = openFileCount
        self.httpStatus = httpStatus
        self.httpLatencyMs = httpLatencyMs
        self.category = category
    }

    /// Overlays `other`'s non-nil values onto this enrichment.
    public mutating func merge(_ other: Enrichment) {
        // `.unknown` must never replace a specific framework.
        if let hint = other.framework, hint != .unknown || framework == nil {
            framework = hint
        }
        projectName = other.projectName ?? projectName
        workingDirectory = other.workingDirectory ?? workingDirectory
        commandPath = other.commandPath ?? commandPath
        openFileCount = other.openFileCount ?? openFileCount
        httpStatus = other.httpStatus ?? httpStatus
        httpLatencyMs = other.httpLatencyMs ?? httpLatencyMs
        category = other.category ?? category
    }
}

public enum FrameworkHint: String, Codable, Hashable, Sendable {
    case nextjs
    case vite
    case cra
    case rails
    case django
    case flask
    case express
    case spring
    case rustRocket
    case rustActix
    case goStdlib
    case nuxt
    case astro
    case svelte
    case remix
    case unknown

    var rowLabel: String? {
        switch self {
        case .nextjs:     return "next.js"
        case .vite:       return "vite"
        case .cra:        return "cra"
        case .rails:      return "rails"
        case .django:     return "django"
        case .flask:      return "flask"
        case .express:    return "express"
        case .spring:     return "spring"
        case .rustRocket: return "rocket"
        case .rustActix:  return "actix"
        case .goStdlib:   return "go"
        case .nuxt:       return "nuxt"
        case .astro:      return "astro"
        case .svelte:     return "svelte"
        case .remix:      return "remix"
        case .unknown:    return nil
        }
    }
}
