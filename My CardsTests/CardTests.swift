// My CardsTests/CardTests.swift
import XCTest
@testable import My_Cards

final class CardTests: XCTestCase {

    func testDecodeFromServerJSON() throws {
        let json = """
        [{"id":1,"name":"Visa","updated_at":"2026-03-10T12:00:00.000000Z"}]
        """.data(using: .utf8)!

        let cards = try Card.makeDecoder().decode([Card].self, from: json)

        XCTAssertEqual(cards.count, 1)
        XCTAssertEqual(cards[0].id, 1)
        XCTAssertEqual(cards[0].name, "Visa")
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        XCTAssertEqual(cards[0].updatedAt, formatter.date(from: "2026-03-10T12:00:00.000000Z"))
    }

    func testRoundTripEncodeDecode() throws {
        let json = """
        [{"id":2,"name":"Amex","updated_at":"2026-04-01T08:30:00.123456Z"}]
        """.data(using: .utf8)!

        let cards = try Card.makeDecoder().decode([Card].self, from: json)
        let encoded = try Card.makeEncoder().encode(cards)
        let decoded = try Card.makeDecoder().decode([Card].self, from: encoded)

        XCTAssertEqual(cards, decoded)
    }

    func testDecodeBadDateThrows() {
        let json = """
        [{"id":1,"name":"X","updated_at":"not-a-date"}]
        """.data(using: .utf8)!

        XCTAssertThrowsError(try Card.makeDecoder().decode([Card].self, from: json)) { error in
            XCTAssertTrue(error is DecodingError)
        }
    }

    func testDecodeDateWithoutFractionalSeconds() {
        let json = """
        [{"id":1,"name":"X","updated_at":"2026-03-10T12:00:00Z"}]
        """.data(using: .utf8)!

        // ISO8601DateFormatter with .withFractionalSeconds rejects dates without fractional seconds.
        // This test documents the known behavior — callers should not rely on this format.
        XCTAssertThrowsError(try Card.makeDecoder().decode([Card].self, from: json))
    }
}
