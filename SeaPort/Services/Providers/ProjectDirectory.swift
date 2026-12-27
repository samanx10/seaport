import Foundation

/// One directory listed once, with its manifests read only if present.
struct ProjectDirectory {
    let path: String
    let entries: Set<String>
    // Eager because both name and framework resolution consult these two.
    let packageManifest: PackageManifest?
    let pyproject: String?
    private let fileSystem: any FileSystemReader

    init?(path: String, fileSystem: any FileSystemReader) {
        guard let entries = fileSystem.listDirectory(path) else { return nil }
        self.path = path
        self.entries = entries
        self.fileSystem = fileSystem
        packageManifest = Self.read("package.json", in: path, entries: entries, fileSystem: fileSystem)
            .flatMap(PackageManifest.decode)
        pyproject = Self.read("pyproject.toml", in: path, entries: entries, fileSystem: fileSystem)
            .flatMap { String(data: $0, encoding: .utf8) }
    }

    func text(named name: String) -> String? {
        Self.read(name, in: path, entries: entries, fileSystem: fileSystem)
            .flatMap { String(data: $0, encoding: .utf8) }
    }

    /// The name declared by the first manifest that has one, else the
    /// folder name when it is a git root.
    var projectName: String? {
        packageManifest?.name
            ?? text(named: "Cargo.toml").flatMap(ManifestParser.tomlName)
            ?? pyproject.flatMap(ManifestParser.tomlName)
            ?? text(named: "go.mod").flatMap(ManifestParser.goModuleName)
            ?? (entries.contains(".git") ? (path as NSString).lastPathComponent : nil)
    }

    private static func read(
        _ name: String,
        in path: String,
        entries: Set<String>,
        fileSystem: any FileSystemReader
    ) -> Data? {
        guard entries.contains(name) else { return nil }
        return fileSystem.read((path as NSString).appendingPathComponent(name))
    }
}

/// The parts of `package.json` SeaPort uses.
struct PackageManifest: Decodable, Equatable {
    let name: String?
    let dependencies: Set<String>

    static func decode(_ data: Data) -> PackageManifest? {
        try? JSONDecoder().decode(PackageManifest.self, from: data)
    }

    private enum CodingKeys: String, CodingKey {
        case name, dependencies, devDependencies, peerDependencies
    }

    private struct PackageKey: CodingKey {
        let stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let name = try? container.decodeIfPresent(String.self, forKey: .name)
        self.name = name?.isEmpty == false ? name : nil
        // Only the keys matter, so version values are never decoded.
        let sections: [CodingKeys] = [.dependencies, .devDependencies, .peerDependencies]
        dependencies = Set(sections.flatMap { section in
            (try? container.nestedContainer(keyedBy: PackageKey.self, forKey: section))?
                .allKeys.map(\.stringValue) ?? []
        })
    }
}

enum ManifestParser {
    /// First quoted `name = "..."` value in a TOML file (Cargo, pyproject).
    static func tomlName(_ content: String) -> String? {
        for line in content.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("name"),
                  let openQuote = trimmed.firstIndex(where: { $0 == "\"" || $0 == "'" })
            else { continue }
            let valueStart = trimmed.index(after: openQuote)
            guard let closeQuote = trimmed[valueStart...].firstIndex(of: trimmed[openQuote]) else {
                continue
            }
            let name = trimmed[valueStart..<closeQuote]
            if !name.isEmpty { return String(name) }
        }
        return nil
    }

    /// Last path component of the `module` directive in `go.mod`.
    static func goModuleName(_ content: String) -> String? {
        for line in content.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("module ") else { continue }
            let modulePath = trimmed.dropFirst("module ".count).trimmingCharacters(in: .whitespaces)
            let name = (modulePath as NSString).lastPathComponent
            return name.isEmpty ? nil : name
        }
        return nil
    }
}
