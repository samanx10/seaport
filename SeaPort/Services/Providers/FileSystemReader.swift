import Foundation

/// The slice of the file system project resolution needs, so tests can
/// supply an in-memory tree.
public protocol FileSystemReader: Sendable {
    /// Entry names directly inside `path`, or `nil` when it isn't a readable directory.
    func listDirectory(_ path: String) -> Set<String>?
    func read(_ path: String) -> Data?
}

public struct RealFileSystem: FileSystemReader {
    /// Manifests are tiny; anything bigger is not worth the IO.
    static let maxReadBytes = 512 * 1024

    public init() {}

    public func listDirectory(_ path: String) -> Set<String>? {
        (try? FileManager.default.contentsOfDirectory(atPath: path)).map(Set.init)
    }

    public func read(_ path: String) -> Data? {
        guard let handle = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: Self.maxReadBytes + 1),
              data.count <= Self.maxReadBytes
        else { return nil }
        return data
    }
}
