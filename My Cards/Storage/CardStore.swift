// My Cards/Storage/CardStore.swift
import Foundation
import Observation

@Observable
final class CardStore {
    var cards: [Card] = []
    /// When the cache last matched the server, from any source (foreground fetch or
    /// background refresh). Persisted so staleness checks survive app relaunches.
    private(set) var lastSyncDate: Date?
    private let fileURL: URL
    private let defaults: UserDefaults
    private let widgetSnapshots: WidgetSnapshotStore

    static let lastSyncDateKey = "lastSyncDate"

    init(
        fileURL: URL = CardStore.defaultFileURL,
        defaults: UserDefaults = .standard,
        widgetSnapshots: WidgetSnapshotStore = WidgetSnapshotStore()
    ) {
        self.fileURL = fileURL
        self.defaults = defaults
        self.widgetSnapshots = widgetSnapshots
        cards = Self.load(from: fileURL)
        lastSyncDate = defaults.object(forKey: Self.lastSyncDateKey) as? Date
    }

    static let defaultFileURL: URL = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("cards.json")

    /// Tail of the persist chain. Not observed — mutating it must never invalidate a view.
    @ObservationIgnored private var persistTask: Task<Void, Never>?

    @MainActor
    func update(from serverCards: [Card]) {
        cards = serverCards
        let now = Date()
        lastSyncDate = now
        defaults.set(now, forKey: Self.lastSyncDateKey)
        widgetSnapshots.write(firstCardName: serverCards.first?.name, lastSyncDate: now)
        let url = fileURL
        // Chain each write behind the previous one. Independent tasks are unordered, so
        // an earlier snapshot could otherwise land last and leave stale data on disk.
        let previous = persistTask
        persistTask = Task.detached(priority: .utility) {
            await previous?.value
            Self.persist(serverCards, to: url)
        }
    }

    /// Re-renders the widgets from the snapshot already on disk (which a background
    /// refresh may have written while its own reload request was throttled).
    func requestWidgetReload() {
        widgetSnapshots.requestReload()
    }

    /// Waits for any in-flight cache write to land.
    @MainActor
    func flushPendingWrites() async {
        await persistTask?.value
    }

    nonisolated private static func persist(_ cards: [Card], to url: URL) {
        guard let data = try? Card.makeEncoder().encode(cards) else { return }
        try? data.write(to: url, options: .atomic)
    }

    nonisolated private static func load(from url: URL) -> [Card] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? Card.makeDecoder().decode([Card].self, from: data)) ?? []
    }
}
