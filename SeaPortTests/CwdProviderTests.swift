import XCTest
@testable import SeaPortCore

final class CwdProviderTests: XCTestCase {

    // MARK: - package.json

    func testPackageManifestDecodesNameAndDependencyKeys() throws {
        let json = #"""
        {
          "name": "my-awesome-app",
          "version": "1.2.3",
          "dependencies": { "react": "^18.0.0" },
          "devDependencies": { "vite": "^5.0.0" },
          "peerDependencies": { "next": { "weird": true } }
        }
        """#
        let manifest = try XCTUnwrap(PackageManifest.decode(Data(json.utf8)))
        XCTAssertEqual(manifest.name, "my-awesome-app")
        XCTAssertEqual(manifest.dependencies, ["react", "vite", "next"])
    }

    func testPackageManifestMissingOrEmptyNameIsNil() {
        XCTAssertNil(PackageManifest.decode(Data(#"{"version": "1.0.0"}"#.utf8))?.name)
        XCTAssertNil(PackageManifest.decode(Data(#"{"name": ""}"#.utf8))?.name)
        XCTAssertNil(PackageManifest.decode(Data(#"{"name": 42}"#.utf8))?.name)
    }

    func testPackageManifestInvalidJsonIsNil() {
        XCTAssertNil(PackageManifest.decode(Data("not json".utf8)))
    }

    // MARK: - Cargo.toml / pyproject.toml

    func testParseCargoTomlName() {
        let toml = """
        [package]
        name = "my-rust-crate"
        version = "0.1.0"
        edition = "2021"
        """
        XCTAssertEqual(ManifestParser.tomlName(toml), "my-rust-crate")
    }

    func testParsePyprojectTomlName() {
        let toml = """
        [project]
        name = "ml-pipeline"
        version = "0.2.0"
        requires-python = ">=3.10"
        """
        XCTAssertEqual(ManifestParser.tomlName(toml), "ml-pipeline")
    }

    func testParsePyprojectPoetryStyle() {
        let toml = """
        [tool.poetry]
        name = "poetry-app"
        version = "0.1.0"
        """
        XCTAssertEqual(ManifestParser.tomlName(toml), "poetry-app")
    }

    func testParseTomlWithSingleQuotes() {
        let toml = """
        [package]
        name = 'single-quoted'
        """
        XCTAssertEqual(ManifestParser.tomlName(toml), "single-quoted")
    }

    func testParseTomlWithoutSpaces() {
        XCTAssertEqual(ManifestParser.tomlName(#"name="tight""#), "tight")
    }

    func testParseTomlNoName() {
        let toml = """
        [package]
        version = "0.1.0"
        """
        XCTAssertNil(ManifestParser.tomlName(toml))
    }

    // MARK: - go.mod

    func testParseGoModExtractsLastPathComponent() {
        let modFile = """
        module github.com/acme/cool-service

        go 1.21

        require (
            github.com/stretchr/testify v1.8.4
        )
        """
        XCTAssertEqual(ManifestParser.goModuleName(modFile), "cool-service")
    }

    func testParseGoModSimpleModuleName() {
        XCTAssertEqual(ManifestParser.goModuleName("module myapp"), "myapp")
    }

    func testParseGoModMissing() {
        XCTAssertNil(ManifestParser.goModuleName("go 1.21"))
    }

    // MARK: - Real file system (temp dir)

    func testRealDirectoryPrefersPackageJsonName() throws {
        let tmp = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tmp) }
        try #"{"name": "from-package-json"}"#.write(
            to: tmp.appendingPathComponent("package.json"), atomically: true, encoding: .utf8
        )

        let directory = ProjectDirectory(path: tmp.path, fileSystem: RealFileSystem())
        XCTAssertEqual(directory?.projectName, "from-package-json")
    }

    func testRealEmptyDirectoryHasNoProjectName() throws {
        let tmp = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tmp) }

        let directory = try XCTUnwrap(ProjectDirectory(path: tmp.path, fileSystem: RealFileSystem()))
        XCTAssertNil(directory.projectName)
    }

    func testRealDirectoryRecognizesGitFolder() throws {
        let tmp = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tmp) }
        try FileManager.default.createDirectory(
            at: tmp.appendingPathComponent(".git"), withIntermediateDirectories: true
        )

        let directory = ProjectDirectory(path: tmp.path, fileSystem: RealFileSystem())
        XCTAssertEqual(directory?.projectName, tmp.lastPathComponent)
    }

    func testRealFileSystemSkipsOversizedFiles() throws {
        let tmp = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tmp) }
        let small = tmp.appendingPathComponent("small")
        let large = tmp.appendingPathComponent("large")
        try Data(repeating: 1, count: RealFileSystem.maxReadBytes).write(to: small)
        try Data(repeating: 1, count: RealFileSystem.maxReadBytes + 1).write(to: large)

        let fs = RealFileSystem()
        XCTAssertEqual(fs.read(small.path)?.count, RealFileSystem.maxReadBytes)
        XCTAssertNil(fs.read(large.path))
        XCTAssertEqual(fs.listDirectory(tmp.path), ["small", "large"])
        XCTAssertNil(fs.listDirectory(small.path))
    }

    // MARK: - Ancestry walk

    func testAncestryStopsBeforeRootAndRespectsDepth() {
        XCTAssertEqual(ProjectResolver.ancestry(of: "/a/b"), ["/a/b", "/a"])
        XCTAssertEqual(ProjectResolver.ancestry(of: "/"), [])
        XCTAssertEqual(ProjectResolver.ancestry(of: "/a/b/c/d/e/f/g").last, "/a/b")
        XCTAssertEqual(ProjectResolver.ancestry(of: "/a/b/c/d/e/f").last, "/a")
    }

    func testResolveFindsManifestInParent() {
        let fs = MockFileSystem(files: [
            "/Users/me/code/proj/package.json": #"{"name": "proj-pkg"}"#,
            "/Users/me/code/proj/src/server/index.js": "",
        ])
        XCTAssertEqual(resolve(fs, cwd: "/Users/me/code/proj/src/server").name, "proj-pkg")
    }

    func testResolveRespectsMaxDepth() {
        let fs = MockFileSystem(files: [
            "/a/package.json": #"{"name": "shallow"}"#,
            "/a/b/c/d/e/f/g/file": "",
        ])
        // Six levels below /a is out of reach, so the folder name wins.
        XCTAssertEqual(resolve(fs, cwd: "/a/b/c/d/e/f/g").name, "g")
        XCTAssertEqual(resolve(fs, cwd: "/a/b/c/d/e/f").name, "shallow")
    }

    // MARK: - .app helper detection

    func testAppBundleNameExtractsBareName() {
        XCTAssertEqual(
            ProjectResolver.appBundleName(from: "/Applications/Adobe XD.app/Contents/MacOS/Adobe XD"),
            "Adobe XD"
        )
        XCTAssertEqual(
            ProjectResolver.appBundleName(from: "/Applications/Slack.app/Contents/MacOS/Slack Helper"),
            "Slack"
        )
    }

    func testAppBundleNameIgnoresNonAppPaths() {
        XCTAssertNil(ProjectResolver.appBundleName(from: "/usr/bin/node"))
        XCTAssertNil(ProjectResolver.appBundleName(from: "/Users/me/proj/server.js"))
    }

    // MARK: - Name resolution end-to-end

    func testResolveUsesCwdManifestFirst() {
        let fs = MockFileSystem(files: [
            "/Users/me/proj/package.json": #"{"name": "from-cwd"}"#,
            "/Users/me/elsewhere/package.json": #"{"name": "decoy"}"#,
        ])
        XCTAssertEqual(resolve(fs, cwd: "/Users/me/proj").name, "from-cwd")
    }

    func testResolveFallsBackToArgsWhenCwdHasNothing() {
        let fs = MockFileSystem(files: [
            "/Users/me/work/myapp/package.json": #"{"name": "myapp-from-args"}"#,
            "/Users/me/work/myapp/dist/server.js": "",
        ])
        let project = resolve(
            fs,
            cwd: "/",
            executable: "/usr/bin/node",
            arguments: ["node", "/Users/me/work/myapp/dist/server.js"]
        )
        XCTAssertEqual(project.name, "myapp-from-args")
    }

    func testResolveIgnoresRelativeAndFlagArguments() {
        let fs = MockFileSystem(files: ["/bin/package.json": #"{"name": "wrong"}"#])
        let project = resolve(fs, cwd: nil, arguments: ["node", "./bin/start", "--config=/bin/x"])
        XCTAssertNil(project.name)
    }

    func testResolveDetectsAppHelperWhenNoProject() {
        let project = resolve(
            MockFileSystem(files: [:]),
            cwd: nil,
            executable: "/Applications/Adobe Creative Cloud.app/Contents/MacOS/Crash Reporter"
        )
        XCTAssertEqual(project.name, "Adobe Creative Cloud")
    }

    func testResolveLastResortFolderName() {
        XCTAssertEqual(resolve(MockFileSystem(files: [:]), cwd: "/Users/me/random-folder").name, "random-folder")
    }

    func testResolveAppHelperBeatsLastResortFolder() {
        // Otherwise users would see "MacOS" as the project.
        let project = resolve(
            MockFileSystem(files: [:]),
            cwd: "/Applications/Notion.app/Contents/MacOS",
            executable: "/Applications/Notion.app/Contents/MacOS/Notion"
        )
        XCTAssertEqual(project.name, "Notion")
    }

    // MARK: - Framework resolution

    func testFrameworkFromConfigFileBeatsDependencies() {
        let fs = MockFileSystem(files: [
            "/p/package.json": #"{"name": "p", "dependencies": {"express": "4"}}"#,
            "/p/vite.config.ts": "",
        ])
        XCTAssertEqual(resolve(fs, cwd: "/p").framework, .vite)
    }

    func testFrameworkFromPackageDependencies() {
        let fs = MockFileSystem(files: [
            "/p/package.json": #"{"dependencies": {"react": "18", "next": "14"}}"#,
        ])
        XCTAssertEqual(resolve(fs, cwd: "/p").framework, .nextjs)
    }

    func testFrameworkFromArgvWhenNoProjectRoot() {
        let project = resolve(
            MockFileSystem(files: [:]),
            cwd: "/tmp/x",
            arguments: ["node", "/opt/app/node_modules/.bin/vite"]
        )
        XCTAssertEqual(project.framework, .vite)
    }

    func testFrameworkFromBackendManifests() {
        let rails = MockFileSystem(files: ["/r/Gemfile": "gem 'rails', '~> 7.1'"])
        XCTAssertEqual(resolve(rails, cwd: "/r").framework, .rails)

        let flask = MockFileSystem(files: ["/f/pyproject.toml": "name = \"api\"\ndependencies = [\"Flask>=3\"]"])
        let project = resolve(flask, cwd: "/f/src")
        XCTAssertEqual(project.framework, .flask)
        XCTAssertEqual(project.name, "api")
    }

    func testFrameworkUsesNearestProjectRootEvenWhenNameComesFromAbove() {
        let fs = MockFileSystem(files: [
            "/repo/.git/HEAD": "",
            "/repo/apps/web/next.config.mjs": "",
        ])
        let project = resolve(fs, cwd: "/repo/apps/web")
        XCTAssertEqual(project.framework, .nextjs)
        XCTAssertEqual(project.name, "repo")
    }

    // MARK: - IO budget

    func testEachDirectoryListedOnceAndManifestsReadOnce() {
        let fs = CountingFileSystem(MockFileSystem(files: [
            "/w/proj/package.json": #"{"dependencies": {"vite": "5"}}"#,
            "/w/proj/pyproject.toml": "name = \"py-name\"",
            "/w/proj/src/main.js": "",
        ]))
        let project = resolve(
            fs,
            cwd: "/w/proj/src",
            arguments: ["node", "/w/proj/src/main.js", "/w/proj/src/other.js"]
        )
        XCTAssertEqual(project.name, "py-name")
        XCTAssertEqual(project.framework, .vite)
        XCTAssertEqual(fs.listings.filter { $0 == "/w/proj/src" }.count, 1)
        XCTAssertEqual(fs.listings.filter { $0 == "/w/proj" }.count, 1)
        XCTAssertEqual(fs.reads.sorted(), ["/w/proj/package.json", "/w/proj/pyproject.toml"])
    }

    func testArgumentWalksSkipDirectoriesAlreadyVisited() {
        let fs = CountingFileSystem(MockFileSystem(files: ["/x/y/a.js": "", "/x/y/b.js": ""]))
        _ = resolve(fs, cwd: "/x/y", arguments: ["node", "/x/y/a.js", "/x/y/b.js"])
        XCTAssertEqual(fs.listings.count, Set(fs.listings).count)
    }

    // MARK: - Helpers

    private func resolve(
        _ fs: any FileSystemReader,
        cwd: String?,
        executable: String? = nil,
        arguments: [String] = []
    ) -> ResolvedProject {
        ProjectResolver(fileSystem: fs).resolve(
            workingDirectory: cwd,
            executablePath: executable,
            arguments: arguments
        )
    }

    private func makeTempDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("seaport-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}

// MARK: - In-memory file systems

/// Directories are implied by the file paths beneath them.
private struct MockFileSystem: FileSystemReader {
    let files: [String: String]

    func listDirectory(_ path: String) -> Set<String>? {
        let prefix = path.hasSuffix("/") ? path : path + "/"
        let names = files.keys.compactMap { file -> String? in
            guard file.hasPrefix(prefix) else { return nil }
            return file.dropFirst(prefix.count).split(separator: "/").first.map(String.init)
        }
        return names.isEmpty ? nil : Set(names)
    }

    func read(_ path: String) -> Data? { files[path].map { Data($0.utf8) } }
}

private final class CountingFileSystem: FileSystemReader, @unchecked Sendable {
    private let base: MockFileSystem
    private let lock = NSLock()
    private var listingLog: [String] = []
    private var readLog: [String] = []

    init(_ base: MockFileSystem) { self.base = base }

    var listings: [String] { lock.withLock { listingLog } }
    var reads: [String] { lock.withLock { readLog } }

    func listDirectory(_ path: String) -> Set<String>? {
        lock.withLock { listingLog.append(path) }
        return base.listDirectory(path)
    }

    func read(_ path: String) -> Data? {
        lock.withLock { readLog.append(path) }
        return base.read(path)
    }
}
