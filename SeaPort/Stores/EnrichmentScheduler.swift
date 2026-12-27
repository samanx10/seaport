import Foundation

/// Runs enrichment for ports that lack it, a few at a time. A port identity
/// (`id` + `firstSeenAt`) has at most one job in flight. Jobs for ports that
/// disappear or restart are cancelled, and their results are dropped.
@MainActor
final class EnrichmentScheduler {
    typealias Enrich = @Sendable (PortInfo) async -> Enrichment
    typealias Deliver = @MainActor (_ id: String, _ firstSeenAt: Date, _ enrichment: Enrichment) -> Void

    private struct Job {
        let token: UUID
        let firstSeenAt: Date
        let task: Task<Void, Never>
    }

    private let maxConcurrentJobs: Int
    private let enrich: Enrich
    private let deliver: Deliver
    private var running: [String: Job] = [:]
    private var queue: [PortInfo] = []

    init(maxConcurrentJobs: Int = 4, enrich: @escaping Enrich, deliver: @escaping Deliver) {
        self.maxConcurrentJobs = maxConcurrentJobs
        self.enrich = enrich
        self.deliver = deliver
    }

    /// Reconciles jobs with the full set of ports that still need enrichment.
    func schedule(_ pending: [PortInfo]) {
        let pendingByID = Dictionary(pending.map { ($0.id, $0.firstSeenAt) }, uniquingKeysWith: { first, _ in first })
        for (id, job) in running where pendingByID[id] != job.firstSeenAt {
            job.task.cancel()
        }
        // A cancelled job keeps its slot until it unwinds; its port waits in the queue.
        queue = pending.filter { running[$0.id]?.task.isCancelled ?? true }
        startQueuedJobs()
    }

    func cancelAll() {
        queue.removeAll()
        for job in running.values { job.task.cancel() }
    }

    private func startQueuedJobs() {
        var index = queue.startIndex
        while running.count < maxConcurrentJobs, index < queue.endIndex {
            guard running[queue[index].id] == nil else {
                index += 1
                continue
            }
            start(queue.remove(at: index))
        }
    }

    private func start(_ port: PortInfo) {
        let token = UUID()
        let task = Task { [weak self, enrich] in
            let enrichment = Task.isCancelled ? nil : await enrich(port)
            self?.finish(port: port, token: token, enrichment: Task.isCancelled ? nil : enrichment)
        }
        running[port.id] = Job(token: token, firstSeenAt: port.firstSeenAt, task: task)
    }

    private func finish(port: PortInfo, token: UUID, enrichment: Enrichment?) {
        guard running[port.id]?.token == token else { return }
        running[port.id] = nil
        if let enrichment { deliver(port.id, port.firstSeenAt, enrichment) }
        startQueuedJobs()
    }
}
