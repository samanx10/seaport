import Foundation

struct ResolvedProject: Equatable {
    var name: String?
    var framework: FrameworkHint?
}

/// Resolves a process's project name and framework from one walk up the
/// directory tree, listing each directory at most once.
///
/// Name strategies, in order of confidence:
///  1. The nearest manifest name (`package.json`, `Cargo.toml`,
///     `pyproject.toml`, `go.mod`) or `.git` folder, walking up from the cwd.
///  2. The same walk from absolute paths in argv, which catches
///     `node /Users/me/proj/server.js` launched from elsewhere.
///  3. The `.app` bundle name when the executable is an app helper.
///  4. The cwd's folder name.
///
/// The framework comes from the nearest cwd ancestor holding a file
/// `FrameworkDetector` reads, else from argv alone.
struct ProjectResolver {
    /// Ancestors checked above the starting directory.
    static let maxAncestorDepth = 5
    /// Bounds IO for processes launched with many file arguments.
    static let maxArgumentPaths = 8

    let fileSystem: any FileSystemReader

    func resolve(workingDirectory: String?, executablePath: String?, arguments: [String]) -> ResolvedProject {
        var visited = Set<String>()
        var name: String?
        var framework: FrameworkHint?
        var isFrameworkSettled = false

        for path in workingDirectory.map(Self.ancestry) ?? [] {
            guard visited.insert(path).inserted,
                  let directory = ProjectDirectory(path: path, fileSystem: fileSystem)
            else { continue }
            if name == nil {
                name = directory.projectName
            }
            if !isFrameworkSettled, FrameworkDetector.isProjectRoot(directory) {
                framework = FrameworkDetector.detect(in: directory, arguments: arguments)
                isFrameworkSettled = true
            }
            if name != nil, isFrameworkSettled { break }
        }

        if !isFrameworkSettled {
            framework = FrameworkDetector.detect(in: nil, arguments: arguments)
        }
        if name == nil {
            name = nameFromArgumentPaths(arguments, skipping: &visited)
                ?? executablePath.flatMap(Self.appBundleName)
                ?? workingDirectory.flatMap(Self.folderName)
        }
        return ResolvedProject(name: name, framework: framework)
    }

    private func nameFromArgumentPaths(_ arguments: [String], skipping visited: inout Set<String>) -> String? {
        // argv[0] is the executable itself.
        let paths = arguments.dropFirst().filter { $0.hasPrefix("/") }.prefix(Self.maxArgumentPaths)
        for path in paths.flatMap(Self.ancestry) where visited.insert(path).inserted {
            if let name = ProjectDirectory(path: path, fileSystem: fileSystem)?.projectName {
                return name
            }
        }
        return nil
    }

    /// `start` followed by up to `maxAncestorDepth` parents, never including `/`.
    static func ancestry(of start: String) -> [String] {
        var paths: [String] = []
        var path = start
        while paths.count <= maxAncestorDepth, !path.isEmpty, path != "/" {
            paths.append(path)
            let parent = (path as NSString).deletingLastPathComponent
            if parent == path { break }
            path = parent
        }
        return paths
    }

    /// `/Applications/Slack.app/Contents/MacOS/Slack Helper` gives "Slack".
    static func appBundleName(from executable: String) -> String? {
        let components = executable.split(separator: "/")
        guard let bundle = components.first(where: { $0.hasSuffix(".app") }) else { return nil }
        let name = bundle.dropLast(".app".count)
        return name.isEmpty ? nil : String(name)
    }

    private static func folderName(_ path: String) -> String? {
        let name = (path as NSString).lastPathComponent
        return name.isEmpty || name == "/" ? nil : name
    }
}
