import Foundation

public protocol SnapshotSource: Sendable {
    func fetchSnapshot() async throws -> Snapshot
}

public protocol EventSink: Sendable {
    func handle(_ events: [NotifiableEvent]) async
}

public actor PollingEngine {
    private let source: SnapshotSource
    private let storage: StorageProtocol
    private let diff: DiffEngine
    private let sink: EventSink
    private var settings: AppSettings

    private var task: Task<Void, Never>?

    public init(
        source: SnapshotSource,
        storage: StorageProtocol,
        sink: EventSink,
        settings: AppSettings = .default,
        diff: DiffEngine = DiffEngine()
    ) {
        self.source = source
        self.storage = storage
        self.sink = sink
        self.settings = settings
        self.diff = diff
    }

    public func updateSettings(_ settings: AppSettings) {
        self.settings = settings
    }

    public func start() {
        task?.cancel()
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.runOnce()
                let interval = await self?.currentInterval() ?? 180
                try? await Task.sleep(nanoseconds: UInt64(max(15, interval)) * 1_000_000_000)
            }
        }
    }

    public func stop() {
        task?.cancel()
        task = nil
    }

    public func runOnce() async {
        do {
            let snapshot = try await source.fetchSnapshot()
            let previous = (try? await storage.loadSnapshot()) ?? .empty
            let rawEvents = diff.events(previous: previous, current: snapshot)
            let filtered = filter(events: rawEvents, settings: settings, snapshot: snapshot)
            try? await storage.saveSnapshot(snapshot)
            await sink.handle(filtered)
        } catch {
            // Swallow errors at the polling boundary; UI surfaces them separately.
        }
    }

    private func currentInterval() -> Int {
        settings.pollingIntervalSeconds
    }

    private func filter(events: [NotifiableEvent], settings: AppSettings, snapshot: Snapshot) -> [NotifiableEvent] {
        let byId = Dictionary(uniqueKeysWithValues: snapshot.pullRequests.map { ($0.id, $0) })
        return events.filter { event in
            guard settings.enabledKinds.contains(event.kind) else { return false }
            guard !settings.mutedPRIds.contains(event.prId) else { return false }
            if let pr = byId[event.prId] {
                return settings.allowsCategory(pr.category)
            }
            return settings.scope != .none
        }
    }
}
