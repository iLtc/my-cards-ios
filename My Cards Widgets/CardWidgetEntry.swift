// My Cards Widgets/CardWidgetEntry.swift
import Foundation
import WidgetKit

struct CardWidgetEntry: TimelineEntry {
    let date: Date
    /// nil = no snapshot on disk yet ("Open My Cards").
    let snapshot: WidgetSnapshot?

    /// The text both widgets show: card name, or a fallback.
    var cardText: String {
        guard let snapshot else { return "Open My Cards" }
        return snapshot.firstCardName ?? "No cards"
    }

    static func loadCurrent(at date: Date = Date()) -> CardWidgetEntry {
        CardWidgetEntry(date: date, snapshot: WidgetSnapshotStore().read())
    }

    static var placeholder: CardWidgetEntry {
        CardWidgetEntry(
            date: Date(),
            snapshot: WidgetSnapshot(firstCardName: "Card Name", lastSyncDate: Date())
        )
    }
}
