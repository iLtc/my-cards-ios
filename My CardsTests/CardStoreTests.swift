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
        store = CardStore(fileURL: tempURL)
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

        let store2 = CardStore(fileURL: tempURL)
        XCTAssertEqual(store2.cards.map(\.name), ["Visa", "Amex"])
    }

    @MainActor
    func testUpdateOverwritesPreviousCache() async {
        store.update(from: [Card(id: 1, name: "Old", updatedAt: Date())])
        store.update(from: [Card(id: 2, name: "New", updatedAt: Date())])
        await store.flushPendingWrites()

        let store2 = CardStore(fileURL: tempURL)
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

        let store2 = CardStore(fileURL: tempURL)
        XCTAssertEqual(store2.cards.map(\.name), ["Card 20"])
    }

    /// The sync date must survive a relaunch so app-open staleness checks work
    /// across cold starts.
    @MainActor
    func testUpdateRecordsLastSyncDateAndItSurvivesRelaunch() async {
        let suiteName = UUID().uuidString
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = CardStore(fileURL: tempURL, defaults: defaults)
        XCTAssertNil(store.lastSyncDate)

        store.update(from: [Card(id: 1, name: "Visa", updatedAt: Date())])
        XCTAssertNotNil(store.lastSyncDate)

        let relaunched = CardStore(fileURL: tempURL, defaults: defaults)
        XCTAssertEqual(relaunched.lastSyncDate, store.lastSyncDate)
    }

    @MainActor
    func testServerDataWinsOnConflict() async {
        store.update(from: [Card(id: 1, name: "Local", updatedAt: Date())])
        store.update(from: [Card(id: 1, name: "Server", updatedAt: Date())])
        await store.flushPendingWrites()

        XCTAssertEqual(store.cards.map(\.name), ["Server"])

        let store2 = CardStore(fileURL: tempURL)
        XCTAssertEqual(store2.cards.map(\.name), ["Server"])
    }
}
