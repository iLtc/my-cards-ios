// My CardsTests/CardStoreTests.swift
import XCTest
@testable import My_Cards

final class CardStoreTests: XCTestCase {
    var tempURL: URL!
    var store: CardStore!

    override func setUp() {
        super.setUp()
        tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString + ".json")
        store = CardStore(fileURL: tempURL, widgetSnapshots: WidgetSnapshotStore(directoryURL: nil, reloadWidgets: {}))
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempURL)
        super.tearDown()
    }

    func testInitialCardsAreEmpty() {
        XCTAssertTrue(store.cards.isEmpty)
    }

    @MainActor
    func testUpdatePersistsCardsToFile() async {
        let cards = [
            Card(id: 1, name: "Visa", updatedAt: Date()),
            Card(id: 2, name: "Amex", updatedAt: Date())
        ]
        store.update(from: cards)
        await store.flushPendingWrites()

        let store2 = CardStore(fileURL: tempURL, widgetSnapshots: WidgetSnapshotStore(directoryURL: nil, reloadWidgets: {}))
        XCTAssertEqual(store2.cards.map(\.name), ["Visa", "Amex"])
    }

    @MainActor
    func testUpdateOverwritesPreviousCache() async {
        store.update(from: [Card(id: 1, name: "Old", updatedAt: Date())])
        store.update(from: [Card(id: 2, name: "New", updatedAt: Date())])
        await store.flushPendingWrites()

        let store2 = CardStore(fileURL: tempURL, widgetSnapshots: WidgetSnapshotStore(directoryURL: nil, reloadWidgets: {}))
        XCTAssertEqual(store2.cards.map(\.name), ["New"])
    }

    /// Asserts the invariant the persist chain exists to guarantee: after a burst of
    /// updates, disk holds the newest snapshot. Scheduling is not controllable from a
    /// test, so this documents the contract rather than forcing a reordering.
    @MainActor
    func testLastUpdateWinsOnDiskAfterRapidUpdates() async {
        for i in 1...20 {
            store.update(from: [Card(id: i, name: "Card \(i)", updatedAt: Date())])
        }
        await store.flushPendingWrites()

        let store2 = CardStore(fileURL: tempURL, widgetSnapshots: WidgetSnapshotStore(directoryURL: nil, reloadWidgets: {}))
        XCTAssertEqual(store2.cards.map(\.name), ["Card 20"])
    }

    /// The sync date must survive a relaunch so app-open staleness checks work
    /// across cold starts.
    @MainActor
    func testUpdateRecordsLastSyncDateAndItSurvivesRelaunch() async {
        let suiteName = UUID().uuidString
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = CardStore(fileURL: tempURL, defaults: defaults, widgetSnapshots: WidgetSnapshotStore(directoryURL: nil, reloadWidgets: {}))
        XCTAssertNil(store.lastSyncDate)

        store.update(from: [Card(id: 1, name: "Visa", updatedAt: Date())])
        XCTAssertNotNil(store.lastSyncDate)

        let relaunched = CardStore(fileURL: tempURL, defaults: defaults, widgetSnapshots: WidgetSnapshotStore(directoryURL: nil, reloadWidgets: {}))
        XCTAssertEqual(relaunched.lastSyncDate, store.lastSyncDate)
    }

    @MainActor
    func testServerDataWinsOnConflict() async {
        store.update(from: [Card(id: 1, name: "Local", updatedAt: Date())])
        store.update(from: [Card(id: 1, name: "Server", updatedAt: Date())])
        await store.flushPendingWrites()

        XCTAssertEqual(store.cards.map(\.name), ["Server"])

        let store2 = CardStore(fileURL: tempURL, widgetSnapshots: WidgetSnapshotStore(directoryURL: nil, reloadWidgets: {}))
        XCTAssertEqual(store2.cards.map(\.name), ["Server"])
    }

    /// Every successful sync must publish the first card to the widgets.
    @MainActor
    func testUpdateWritesWidgetSnapshot() {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        var reloadCount = 0
        let snapshots = WidgetSnapshotStore(directoryURL: dir, reloadWidgets: { reloadCount += 1 })
        let store = CardStore(fileURL: tempURL, widgetSnapshots: snapshots)

        store.update(from: [
            Card(id: 1, name: "Visa", updatedAt: Date()),
            Card(id: 2, name: "Amex", updatedAt: Date())
        ])

        let snapshot = snapshots.read()
        XCTAssertEqual(snapshot?.firstCardName, "Visa")
        XCTAssertEqual(reloadCount, 1)
        XCTAssertEqual(
            snapshot?.lastSyncDate.timeIntervalSince1970 ?? 0,
            store.lastSyncDate?.timeIntervalSince1970 ?? -1,
            accuracy: 0.001
        )
    }

    /// Foregrounding the app pushes a widget reload through the store without
    /// mutating cards or the snapshot.
    @MainActor
    func testRequestWidgetReloadForwardsToSnapshotStore() {
        var reloadCount = 0
        let snapshots = WidgetSnapshotStore(directoryURL: nil, reloadWidgets: { reloadCount += 1 })
        let store = CardStore(fileURL: tempURL, widgetSnapshots: snapshots)

        store.requestWidgetReload()

        XCTAssertEqual(reloadCount, 1)
        XCTAssertTrue(store.cards.isEmpty)
    }

    @MainActor
    func testUpdateWithEmptyListWritesSnapshotWithNilName() {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let snapshots = WidgetSnapshotStore(directoryURL: dir, reloadWidgets: {})
        let store = CardStore(fileURL: tempURL, widgetSnapshots: snapshots)

        store.update(from: [])

        let snapshot = snapshots.read()
        XCTAssertNotNil(snapshot)
        XCTAssertNil(snapshot?.firstCardName)
    }
}
