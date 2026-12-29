import Foundation

/// Owns the scan loop. Each scan asks the `PortSource` for listeners, carries
/// `firstSeenAt` forward for known ports, and reports completion. Rows are
/// sent only when they changed.
public actor PortScanner {

    private struct Loop {
        let interval: Duration
        let task: Task<Void, Never>
    }

    private let source: any PortSource
    private var lastPorts: [PortInfo] = []
    private var firstSeenByID: [String: Date] = [:]
    private var lastScanAt: Date?
    private var lastScanFailed = false
    private var loop: Loop?
    private var activeScan: Task<Void, Never>?
    private var continuation: AsyncStream<ScanUpdate>.Continuation?

    // Test hooks.
    private(set) var changeCount = 0
    var currentPorts: [PortInfo] { lastPorts }

    public init(source: any PortSource) {
        self.source = source
    }

    /// Single subscriber. Replays the current state so a late subscriber or a
    /// restarted store starts from the latest scan.
    func updates() -> AsyncStream<ScanUpdate> {
        let (stream, next) = AsyncStream<ScanUpdate>.makeStream(bufferingPolicy: .bufferingNewest(8))
        guard !Task.isCancelled else {
            next.finish()
            return stream
        }
        continuation?.finish()
        continuation = next
        if let lastScanAt {
            next.yield(ScanUpdate(completedAt: lastScanAt, changedPorts: lastPorts))
        }
        if lastScanFailed { next.yield(.failure) }
        return stream
    }

    /// Scans every `interval`, or stops automatic scanning when nil. Restarting
    /// with the current interval is a no-op. An in-flight scan keeps running.
    public func start(interval: Duration?, scansImmediately: Bool = true) {
        guard !Task.isCancelled, loop?.interval != interval else { return }
        loop?.task.cancel()
        loop = nil
        guard let interval, interval > .zero else { return }
        let task = Task { [weak self] in
            let clock = ContinuousClock()
            // Generous tolerance lets the system coalesce our wakeups with others.
            let tolerance = interval / 10
            var deadline = clock.now
            if !scansImmediately {
                deadline += interval
                try? await clock.sleep(until: deadline, tolerance: tolerance)
            }
            while !Task.isCancelled {
                guard self != nil else { return }
                await self?.refreshNow()
                deadline += interval
                let now = clock.now
                // After a stall or sleep, skip missed ticks instead of catching up.
                if deadline <= now { deadline = now + interval }
                try? await clock.sleep(until: deadline, tolerance: tolerance)
            }
        }
        loop = Loop(interval: interval, task: task)
    }

    /// Stops polling and cancels the active scan. Safe to call repeatedly.
    public func stop() {
        loop?.task.cancel()
        loop = nil
        activeScan?.cancel()
    }

    /// Scans now, or joins the scan already in progress.
    public func refreshNow() async {
        while !Task.isCancelled {
            if let activeScan {
                await activeScan.value
                if !activeScan.isCancelled { return }
                continue
            }
            let scan = Task {
                await performScan()
                activeScan = nil
            }
            activeScan = scan
            await scan.value
            return
        }
    }

    func stillListening(_ port: PortInfo) async -> Bool {
        let priorScan = lastScanAt
        await refreshNow()
        return !Task.isCancelled && !lastScanFailed && lastScanAt != priorScan && lastPorts.contains {
            $0.id == port.id && $0.firstSeenAt == port.firstSeenAt && $0.processName == port.processName
        }
    }

    private func performScan() async {
        do {
            let scanned = try await source.snapshot()
            try Task.checkCancellation()
            let ports = scanned.map { port in
                firstSeenByID[port.id].map(port.withFirstSeenAt) ?? port
            }
            let changed = ports != lastPorts
            if changed {
                lastPorts = ports
                firstSeenByID = Dictionary(ports.map { ($0.id, $0.firstSeenAt) }, uniquingKeysWith: { first, _ in first })
                changeCount += 1
            }
            let completedAt = Date()
            lastScanFailed = false
            lastScanAt = completedAt
            continuation?.yield(ScanUpdate(completedAt: completedAt, changedPorts: changed ? ports : nil))
        } catch {
            guard !Task.isCancelled else { return }
            lastScanFailed = true
            continuation?.yield(.failure)
        }
    }

    deinit {
        loop?.task.cancel()
        continuation?.finish()
    }
}

struct ScanUpdate: Sendable {
    let completedAt: Date
    let changedPorts: [PortInfo]?
    var failed = false

    static var failure: Self { Self(completedAt: Date(), changedPorts: nil, failed: true) }
}
