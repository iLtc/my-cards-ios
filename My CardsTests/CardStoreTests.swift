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

    private func waitForPersist() {
        let exp = expectation(description: "persist")
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.5) { exp.fulfill() }
        wait(for: [exp], timeout: 1.0)
    }

    @MainActor
    func testUpdatePersistsCardsToFile() {
        let cards = [
            Card(id: 1, name: "Visa", updatedAt: Date()),
            Card(id: 2, name: "Amex", updatedAt: Date())
        ]
        store.update(from: cards)
        waitForPersist()

        let store2 = CardStore(fileURL: tempURL)
        XCTAssertEqual(store2.cards.count, 2)
        XCTAssertEqual(store2.cards[0].name, "Visa")
        XCTAssertEqual(store2.cards[1].name, "Amex")
    }

    @MainActor
    func testUpdateOverwritesPreviousCache() {
        store.update(from: [Card(id: 1, name: "Old", updatedAt: Date())])
        store.update(from: [Card(id: 2, name: "New", updatedAt: Date())])
        waitForPersist()

        let store2 = CardStore(fileURL: tempURL)
        XCTAssertEqual(store2.cards.count, 1)
        XCTAssertEqual(store2.cards[0].name, "New")
    }

    @MainActor
    func testServerDataWinsOnConflict() {
        store.update(from: [Card(id: 1, name: "Local", updatedAt: Date())])
        store.update(from: [Card(id: 1, name: "Server", updatedAt: Date())])
        waitForPersist()

        XCTAssertEqual(store.cards[0].name, "Server")

        let store2 = CardStore(fileURL: tempURL)
        XCTAssertEqual(store2.cards.count, 1)
        XCTAssertEqual(store2.cards[0].name, "Server")
    }
}
