// My Cards/Storage/RefreshLogStore.swift
import Foundation
import Observation

@Observable
final class RefreshLogStore {
    /// The file is trimmed to this many entries (oldest dropped) to bound growth.
    static let maxEntries = 200

    private(set) var entries: [RefreshLogEntry] = []
    private let fileURL: URL

    init(fileURL: URL = RefreshLogStore.defaultFileURL) {
        self.fileURL = fileURL
        entries = Self.load(from: fileURL)
    }

    static let defaultFileURL: URL = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("refresh_log.json")

    /// Tail of the persist chain. Not observed — mutating it must never invalidate a view.
    @ObservationIgnored private var persistTask: Task<Void, Never>?

    @MainActor
    func append(trigger: RefreshTrigger, success: Bool, date: Date = Date()) {
        entries.append(RefreshLogEntry(id: UUID(), date: date, trigger: trigger, success: success))
        if entries.count > Self.maxEntries {
            entries.removeFirst(entries.count - Self.maxEntries)
        }
        persist()
    }

    @MainActor
    func clear() {
        entries = []
        persist()
    }

    /// Waits for any in-flight log write to land.
    @MainActor
    func flushPendingWrites() async {
        await persistTask?.value
    }

    @MainActor
    private func persist() {
        let snapshot = entries
        let url = fileURL
        // Chain each write behind the previous one. Independent tasks are unordered, so
        // an earlier snapshot could otherwise land last and leave stale data on disk.
        let previous = persistTask
        persistTask = Task.detached(priority: .utility) {
            await previous?.value
            Self.persist(snapshot, to: url)
        }
    }

    nonisolated private static func persist(_ entries: [RefreshLogEntry], to url: URL) {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: url, options: .atomic)
    }

    nonisolated private static func load(from url: URL) -> [RefreshLogEntry] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([RefreshLogEntry].self, from: data)) ?? []
    }
}
