// My CardsTests/WidgetSnapshotTests.swift
import XCTest
@testable import My_Cards

final class WidgetSnapshotTests: XCTestCase {
    func testRoundTripPreservesFields() throws {
        let original = WidgetSnapshot(firstCardName: "Costco Anywhere", lastSyncDate: Date())
        let data = try WidgetSnapshot.makeEncoder().encode(original)
        let decoded = try WidgetSnapshot.makeDecoder().decode(WidgetSnapshot.self, from: data)

        XCTAssertEqual(decoded.firstCardName, "Costco Anywhere")
        // ISO8601 fractional seconds keep millisecond precision only.
        XCTAssertEqual(
            decoded.lastSyncDate.timeIntervalSince1970,
            original.lastSyncDate.timeIntervalSince1970,
            accuracy: 0.001
        )
    }

    func testRoundTripPreservesNilCardName() throws {
        let original = WidgetSnapshot(firstCardName: nil, lastSyncDate: Date())
        let data = try WidgetSnapshot.makeEncoder().encode(original)
        let decoded = try WidgetSnapshot.makeDecoder().decode(WidgetSnapshot.self, from: data)

        XCTAssertNil(decoded.firstCardName)
    }

    func testDecodesSpecWireFormat() throws {
        let json = #"{"firstCardName":"Costco Anywhere","lastSyncDate":"2026-07-28T14:32:05.123Z"}"#
        let decoded = try WidgetSnapshot.makeDecoder()
            .decode(WidgetSnapshot.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.firstCardName, "Costco Anywhere")
        XCTAssertEqual(decoded.lastSyncDate.timeIntervalSince1970, 1_785_249_125.123, accuracy: 0.001)
    }
}
