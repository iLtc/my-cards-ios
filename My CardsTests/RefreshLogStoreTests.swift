// My CardsTests/RefreshLogStoreTests.swift
import XCTest
@testable import My_Cards

final class RefreshLogStoreTests: XCTestCase {
    private var tempURL: URL!

    override func setUp() {
        super.setUp()
        tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString + ".json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempURL)
        super.tearDown()
    }

    @MainActor
    func testAppendPersistsToDiskAndReloads() async {
        let store = RefreshLogStore(fileURL: tempURL)
        store.append(trigger: .pullToRefresh, success: true)
        store.append(trigger: .backgroundRefresh, success: false)
        await store.flushPendingWrites()

        let reloaded = RefreshLogStore(fileURL: tempURL)
        XCTAssertEqual(reloaded.entries, store.entries)
        XCTAssertEqual(reloaded.entries.map(\.trigger), [.pullToRefresh, .backgroundRefresh])
        XCTAssertEqual(reloaded.entries.map(\.success), [true, false])
    }

    @MainActor
    func testClearRemovesAllEntriesIncludingOnDisk() async {
        let store = RefreshLogStore(fileURL: tempURL)
        store.append(trigger: .appOpen, success: true)
        store.clear()
        await store.flushPendingWrites()

        XCTAssertTrue(store.entries.isEmpty)
        XCTAssertTrue(RefreshLogStore(fileURL: tempURL).entries.isEmpty)
    }

    @MainActor
    func testLogIsTrimmedToMaxEntriesKeepingTheNewest() async {
        let store = RefreshLogStore(fileURL: tempURL)
        let overflow = 5
        for i in 0..<(RefreshLogStore.maxEntries + overflow) {
            store.append(trigger: .appOpen, success: true, date: Date(timeIntervalSince1970: Double(i)))
        }

        XCTAssertEqual(store.entries.count, RefreshLogStore.maxEntries)
        XCTAssertEqual(store.entries.first?.date, Date(timeIntervalSince1970: Double(overflow)))
    }

    @MainActor
    func testCorruptFileLoadsAsEmptyLog() throws {
        try Data("not json".utf8).write(to: tempURL)
        XCTAssertTrue(RefreshLogStore(fileURL: tempURL).entries.isEmpty)
    }
}
