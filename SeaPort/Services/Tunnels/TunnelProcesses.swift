import Foundation
import os

enum TunnelBinary {
    /// GUI apps don't inherit the shell PATH, so look in the Homebrew
    /// prefixes for Apple Silicon and Intel.
    static func path(named name: String) -> String? {
        ["/opt/homebrew/bin/\(name)", "/usr/local/bin/\(name)"]
            .first { FileManager.default.isExecutableFile(atPath: $0) }
    }
}

/// One provider's running tunnel processes, keyed by local port.
final class TunnelProcesses: Sendable {
    typealias LineParser = @Sendable (String) throws -> URL?

    private let processes = OSAllocatedUnfairLock(initialState: [UInt16: Process]())
    private let locate: @Sendable (String) -> String?

    init(locate: @escaping @Sendable (String) -> String? = { TunnelBinary.path(named: $0) }) {
        self.locate = locate
    }

    /// Runs `executable` for `port`. Each output line goes to `parseLine`,
    /// which returns the public URL when it finds one or throws to fail the
    /// tunnel. `lookUpURL` runs alongside the process as a second URL source.
    func launch(
        _ executable: String,
        arguments: [String],
        port: UInt16,
        parseLine: @escaping LineParser,
        lookUpURL: (@Sendable () async -> URL?)? = nil
    ) -> TunnelURLStream {
        AsyncThrowingStream { continuation in
            guard let path = locate(executable) else {
                continuation.finish(throwing: TunnelFailure.error("\(executable) is not installed."))
                return
            }

            let process = Process()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = arguments
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe

            let output = ProcessOutput { status in
                continuation.finish(throwing: TunnelFailure.exited(status: status))
            }
            pipe.fileHandleForReading.readabilityHandler = { handle in
                let chunk = handle.availableData
                let isEndOfFile = chunk.isEmpty
                if isEndOfFile { handle.readabilityHandler = nil }
                do {
                    for line in output.lines(in: chunk) {
                        if let url = try parseLine(line) { continuation.yield(url) }
                    }
                } catch {
                    continuation.finish(throwing: error)
                }
                if isEndOfFile { output.markClosed() }
            }
            process.terminationHandler = { output.markExited($0.terminationStatus) }

            let lookupTask = lookUpURL.map { lookUp in
                Task {
                    if let url = await lookUp() { continuation.yield(url) }
                }
            }
            processes.withLock { $0[port] = process }
            continuation.onTermination = { [weak self] _ in
                lookupTask?.cancel()
                self?.terminate(port: port, matching: process)
            }

            do {
                try process.run()
            } catch {
                pipe.fileHandleForReading.readabilityHandler = nil
                continuation.finish(throwing: error)
            }
        }
    }

    /// `expected` guards against a late callback from a previous session
    /// stopping its replacement.
    func terminate(port: UInt16, matching expected: Process? = nil) {
        let process = processes.withLock { active -> Process? in
            if let expected, active[port] !== expected { return nil }
            return active.removeValue(forKey: port)
        }
        if let process, process.isRunning { process.terminate() }
    }
}

/// Reports exit only after output is fully drained, because the last lines
/// usually carry the reason the process died.
private final class ProcessOutput: Sendable {
    private struct State {
        var buffer = LineBuffer()
        var isClosed = false
        var exitStatus: Int32?
    }

    private let state = OSAllocatedUnfairLock(initialState: State())
    private let onExit: @Sendable (Int32) -> Void

    init(onExit: @escaping @Sendable (Int32) -> Void) {
        self.onExit = onExit
    }

    /// An empty chunk means end of file and flushes the unterminated tail.
    func lines(in chunk: Data) -> [String] {
        state.withLock { chunk.isEmpty ? $0.buffer.flush() : $0.buffer.append(chunk) }
    }

    func markClosed() {
        let status = state.withLock { state -> Int32? in
            state.isClosed = true
            return state.exitStatus
        }
        if let status { onExit(status) }
    }

    func markExited(_ status: Int32) {
        let isClosed = state.withLock { state -> Bool in
            state.exitStatus = status
            return state.isClosed
        }
        if isClosed { onExit(status) }
    }
}

/// Splits a byte stream into lines, keeping a line cut across reads intact.
struct LineBuffer {
    static let maxPendingBytes = 16 * 1024
    private static let newline = UInt8(ascii: "\n")

    private var pending = Data()

    mutating func append(_ chunk: Data) -> [String] {
        pending.append(chunk)
        guard let lastNewline = pending.lastIndex(of: Self.newline) else {
            return pending.count > Self.maxPendingBytes ? flush() : []
        }
        let lines = pending[..<lastNewline]
            .split(separator: Self.newline)
            .map { String(decoding: $0, as: UTF8.self) }
        pending.removeSubrange(...lastNewline)
        return lines
    }

    mutating func flush() -> [String] {
        defer { pending.removeAll() }
        return pending.isEmpty ? [] : [String(decoding: pending, as: UTF8.self)]
    }
}
