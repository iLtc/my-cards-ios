// My CardsTests/BackgroundRefreshHandlerTests.swift
import XCTest
@testable import My_Cards

final class BackgroundRefreshHandlerTests: XCTestCase {
    var cardsURL: URL!
    var logURL: URL!
    var snapshotDir: URL!
    var mockSession: MockURLSession!
    var client: APIClient!

    override func setUp() {
        super.setUp()
        let base = UUID().uuidString
        cardsURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(base + "-cards.json")
        logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(base + "-log.json")
        snapshotDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(base + "-snapshots", isDirectory: true)
        try? FileManager.default.createDirectory(at: snapshotDir, withIntermediateDirectories: true)
        mockSession = MockURLSession()
        client = APIClient(baseURL: URL(string: "http://localhost:8000")!, session: mockSession)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: cardsURL)
        try? FileManager.default.removeItem(at: logURL)
        try? FileManager.default.removeItem(at: snapshotDir)
        super.tearDown()
    }

    private func makeStore(reloadWidgets: @escaping () -> Void = {}) -> CardStore {
        CardStore(
            fileURL: cardsURL,
            widgetSnapshots: WidgetSnapshotStore(directoryURL: snapshotDir, reloadWidgets: reloadWidgets)
        )
    }

    /// The background task is suspended right after completing, so both the card
    /// cache and the log entry must be on disk when performRefresh returns.
    @MainActor
    func testPerformRefreshSuccessPersistsCacheAndLogBeforeReturning() async {
        mockSession.stubbedData = Data("""
        [{"id":1,"name":"Visa","updated_at":"2026-03-10T12:00:00.000000Z"}]
        """.utf8)
        let store = makeStore()
        let log = RefreshLogStore(fileURL: logURL)

        let success = await BackgroundRefreshHandler.performRefresh(
            client: client, cardStore: store, refreshLog: log
        )

        XCTAssertTrue(success)
        XCTAssertEqual(store.cards.map(\.name), ["Visa"])

        let relaunchedStore = makeStore()
        XCTAssertEqual(relaunchedStore.cards.map(\.name), ["Visa"])

        let relaunchedLog = RefreshLogStore(fileURL: logURL)
        XCTAssertEqual(relaunchedLog.entries.last?.trigger, .backgroundRefresh)
        XCTAssertEqual(relaunchedLog.entries.last?.success, true)
    }

    /// The widget snapshot must be published from the background path too — this
    /// is what puts the new sync time where the widget extension can read it.
    @MainActor
    func testPerformRefreshPublishesWidgetSnapshot() async {
        mockSession.stubbedData = Data("""
        [{"id":7,"name":"Amex","updated_at":"2026-03-10T12:00:00.000000Z"}]
        """.utf8)
        var reloadCount = 0
        let store = makeStore(reloadWidgets: { reloadCount += 1 })
        let log = RefreshLogStore(fileURL: logURL)

        _ = await BackgroundRefreshHandler.performRefresh(
            client: client, cardStore: store, refreshLog: log
        )

        let snapshot = WidgetSnapshotStore(directoryURL: snapshotDir, reloadWidgets: {}).read()
        XCTAssertEqual(snapshot?.firstCardName, "Amex")
        XCTAssertEqual(reloadCount, 1)
    }

    @MainActor
    func testPerformRefreshFailureLogsFailureAndKeepsCache() async {
        mockSession.stubbedStatusCode = 500
        let store = makeStore()
        let log = RefreshLogStore(fileURL: logURL)

        let success = await BackgroundRefreshHandler.performRefresh(
            client: client, cardStore: store, refreshLog: log
        )

        XCTAssertFalse(success)
        XCTAssertTrue(store.cards.isEmpty)

        let relaunchedLog = RefreshLogStore(fileURL: logURL)
        XCTAssertEqual(relaunchedLog.entries.last?.trigger, .backgroundRefresh)
        XCTAssertEqual(relaunchedLog.entries.last?.success, false)
    }
}
