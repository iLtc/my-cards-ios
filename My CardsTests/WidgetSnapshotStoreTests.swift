// My CardsTests/WidgetSnapshotStoreTests.swift
import XCTest
@testable import My_Cards

final class WidgetSnapshotStoreTests: XCTestCase {
    var tempDir: URL!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    func testWriteThenReadRoundTrips() {
        let store = WidgetSnapshotStore(directoryURL: tempDir, reloadWidgets: {})
        let syncDate = Date()

        store.write(firstCardName: "Visa", lastSyncDate: syncDate)

        let snapshot = store.read()
        XCTAssertEqual(snapshot?.firstCardName, "Visa")
        XCTAssertEqual(
            snapshot?.lastSyncDate.timeIntervalSince1970 ?? 0,
            syncDate.timeIntervalSince1970,
            accuracy: 0.001
        )
    }

    func testWriteNilCardNameRoundTrips() {
        let store = WidgetSnapshotStore(directoryURL: tempDir, reloadWidgets: {})

        store.write(firstCardName: nil, lastSyncDate: Date())

        let snapshot = store.read()
        XCTAssertNotNil(snapshot)
        XCTAssertNil(snapshot?.firstCardName)
    }

    func testWriteOverwritesPreviousSnapshot() {
        let store = WidgetSnapshotStore(directoryURL: tempDir, reloadWidgets: {})

        store.write(firstCardName: "Old", lastSyncDate: Date())
        store.write(firstCardName: "New", lastSyncDate: Date())

        XCTAssertEqual(store.read()?.firstCardName, "New")
    }

    func testReadReturnsNilWhenFileMissing() {
        let store = WidgetSnapshotStore(directoryURL: tempDir, reloadWidgets: {})
        XCTAssertNil(store.read())
    }

    func testReadReturnsNilForCorruptFile() throws {
        let fileURL = tempDir.appendingPathComponent(WidgetSnapshotStore.fileName)
        try Data("not json".utf8).write(to: fileURL)

        let store = WidgetSnapshotStore(directoryURL: tempDir, reloadWidgets: {})
        XCTAssertNil(store.read())
    }

    func testWriteRequestsWidgetReload() {
        var reloadCount = 0
        let store = WidgetSnapshotStore(directoryURL: tempDir, reloadWidgets: { reloadCount += 1 })

        store.write(firstCardName: "Visa", lastSyncDate: Date())

        XCTAssertEqual(reloadCount, 1)
    }

    /// The app pushes a reload on foregrounding to recover from throttled
    /// background reloads; it must not rewrite the snapshot.
    func testRequestReloadInvokesReloadWithoutWritingSnapshot() {
        var reloadCount = 0
        let store = WidgetSnapshotStore(directoryURL: tempDir, reloadWidgets: { reloadCount += 1 })

        store.requestReload()

        XCTAssertEqual(reloadCount, 1)
        XCTAssertNil(store.read())
    }

    func testNilDirectoryIsNoOp() {
        var reloadCount = 0
        let store = WidgetSnapshotStore(directoryURL: nil, reloadWidgets: { reloadCount += 1 })

        store.write(firstCardName: "Visa", lastSyncDate: Date())

        XCTAssertNil(store.read())
        XCTAssertEqual(reloadCount, 0)
    }
}
