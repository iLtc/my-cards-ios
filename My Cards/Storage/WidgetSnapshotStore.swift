// My Cards/Storage/WidgetSnapshotStore.swift
import Foundation
import WidgetKit

/// Publishes the widget snapshot to the App Group container shared with the
/// widget extension, and asks WidgetKit to re-render after each write.
/// Becomes a no-op when the container is unavailable (missing entitlement).
nonisolated final class WidgetSnapshotStore {
    static let appGroupID = "group.io.iltc.mycards"
    static let fileName = "widget_snapshot.json"

    private let fileURL: URL?
    private let reloadWidgets: () -> Void

    init(
        directoryURL: URL? = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: WidgetSnapshotStore.appGroupID),
        reloadWidgets: @escaping () -> Void = { WidgetCenter.shared.reloadAllTimelines() }
    ) {
        fileURL = directoryURL?.appendingPathComponent(Self.fileName)
        self.reloadWidgets = reloadWidgets
    }

    /// Same silent-failure policy as the cards.json persist: widgets simply
    /// keep their previous content if a write fails.
    func write(firstCardName: String?, lastSyncDate: Date) {
        guard let fileURL else { return }
        let snapshot = WidgetSnapshot(firstCardName: firstCardName, lastSyncDate: lastSyncDate)
        guard let data = try? WidgetSnapshot.makeEncoder().encode(snapshot) else { return }
        try? data.write(to: fileURL, options: .atomic)
        reloadWidgets()
    }

    /// Asks WidgetKit to re-render from the existing snapshot without rewriting it.
    /// Reload requests made while the app is backgrounded count against WidgetKit's
    /// reload budget and can be dropped; foreground requests are always honored, so
    /// the app pushes one of these on every activation to catch up.
    func requestReload() {
        reloadWidgets()
    }

    func read() -> WidgetSnapshot? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? WidgetSnapshot.makeDecoder().decode(WidgetSnapshot.self, from: data)
    }
}
