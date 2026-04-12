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

    func testUpdatePersistsCardsToFile() throws {
        let cards = [
            Card(id: 1, name: "Visa", updatedAt: Date()),
            Card(id: 2, name: "Amex", updatedAt: Date())
        ]
        store.update(from: cards)

        // New store from same URL should load the cards
        let store2 = CardStore(fileURL: tempURL)
        XCTAssertEqual(store2.cards.count, 2)
        XCTAssertEqual(store2.cards[0].name, "Visa")
        XCTAssertEqual(store2.cards[1].name, "Amex")
    }

    func testUpdateOverwritesPreviousCache() {
        store.update(from: [Card(id: 1, name: "Old", updatedAt: Date())])
        store.update(from: [Card(id: 2, name: "New", updatedAt: Date())])

        let store2 = CardStore(fileURL: tempURL)
        XCTAssertEqual(store2.cards.count, 1)
        XCTAssertEqual(store2.cards[0].name, "New")
    }

    func testServerDataWinsOnConflict() {
        // Pre-populate the file with one card
        store.update(from: [Card(id: 1, name: "Local", updatedAt: Date())])

        // Server returns a different set — update should overwrite completely
        let serverCards = [Card(id: 1, name: "Server", updatedAt: Date())]
        store.update(from: serverCards)

        XCTAssertEqual(store.cards[0].name, "Server")
    }
}
