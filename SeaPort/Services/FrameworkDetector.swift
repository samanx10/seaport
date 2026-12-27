import Foundation

/// Infers the framework from a project directory and the process argv,
/// complementing the HTTP probe.
///
/// Order of confidence, highest first:
///   1. A known config file (`next.config.*`, `vite.config.*`, `manage.py`, …).
///   2. A dev-tool dependency in `package.json` (`next`, `vite`, …).
///   3. A token in argv (`next`, `vite`, `react-scripts`, …).
///   4. Backend manifests: `Gemfile` with `rails`, `pyproject.toml` with
///      `django` or `flask`.
enum FrameworkDetector {

    /// Checked in order; the first file present wins.
    private static let configFiles: [(name: String, hint: FrameworkHint)] = [
        ("next.config.js", .nextjs), ("next.config.mjs", .nextjs), ("next.config.ts", .nextjs),
        ("vite.config.js", .vite), ("vite.config.ts", .vite), ("vite.config.mjs", .vite),
        ("astro.config.mjs", .astro), ("astro.config.ts", .astro), ("astro.config.js", .astro),
        ("nuxt.config.ts", .nuxt), ("nuxt.config.js", .nuxt),
        ("svelte.config.js", .svelte), ("svelte.config.ts", .svelte),
        ("remix.config.js", .remix), ("remix.config.mjs", .remix),
        ("manage.py", .django),
    ]

    /// More specific tools first, so Next (which depends on React) beats a bare match.
    private static let dependencyHints: [(package: String, hint: FrameworkHint)] = [
        ("next", .nextjs),
        ("nuxt", .nuxt),
        ("astro", .astro),
        ("@remix-run/dev", .remix),
        ("@sveltejs/kit", .svelte),
        ("svelte", .svelte),
        ("vite", .vite),
        ("react-scripts", .cra),
        ("express", .express),
        ("@nestjs/core", .express),
    ]

    private static let markerFiles: Set<String> =
        Set(configFiles.map(\.name)).union(["package.json", "Gemfile", "pyproject.toml"])

    /// True when `directory` holds any file this detector reads, which
    /// makes it the project root for framework purposes.
    static func isProjectRoot(_ directory: ProjectDirectory) -> Bool {
        !directory.entries.isDisjoint(with: markerFiles)
    }

    /// `nil` when nothing matches, leaving room for the HTTP probe's hint.
    static func detect(in directory: ProjectDirectory?, arguments: [String]) -> FrameworkHint? {
        if let directory {
            if let match = configFiles.first(where: { directory.entries.contains($0.name) }) {
                return match.hint
            }
            if let dependencies = directory.packageManifest?.dependencies,
               let match = dependencyHints.first(where: { dependencies.contains($0.package) }) {
                return match.hint
            }
        }
        if let hint = argvHint(arguments) { return hint }
        guard let directory else { return nil }

        if let gemfile = directory.text(named: "Gemfile"),
           gemfile.range(of: #"\brails\b"#, options: .regularExpression) != nil {
            return .rails
        }
        if let pyproject = directory.pyproject?.lowercased() {
            if pyproject.contains("django") { return .django }
            if pyproject.contains("flask") { return .flask }
        }
        return nil
    }

    static func argvHint(_ arguments: [String]) -> FrameworkHint? {
        for argument in arguments {
            let arg = argument.lowercased()
            if arg == "next" || arg.hasSuffix("/next") || arg.contains("node_modules/next") { return .nextjs }
            if arg.contains("react-scripts") { return .cra }
            if arg == "vite" || arg.hasSuffix("/vite") || arg.contains("node_modules/vite") { return .vite }
            if arg.contains("node_modules") {
                if arg.contains("astro") { return .astro }
                if arg.contains("nuxt") { return .nuxt }
            }
            if arg.contains("@remix-run") { return .remix }
            if arg.contains("svelte-kit") { return .svelte }
            if arg.hasSuffix("manage.py") { return .django }
            if arg == "rails" || arg.contains("rails server") { return .rails }
            if arg == "flask" || arg.hasSuffix("/flask") { return .flask }
        }
        return nil
    }
}
