// My CardsTests/CardListViewModelTests.swift
import XCTest
@testable import My_Cards

/// A session that always fails with a chosen error.
private final class FailingURLSession: URLSessionProtocol {
    let error: Error
    init(error: Error) { self.error = error }
    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        throw error
    }
}

/// A session that succeeds but only after its enclosing task has had a chance to be cancelled.
private final class SlowURLSession: URLSessionProtocol {
    let payload: Data
    init(payload: Data) { self.payload = payload }
    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await Task.sleep(for: .milliseconds(50))
        let response = HTTPURLResponse(
            url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil
        )!
        return (payload, response)
    }
}

final class CardListViewModelTests: XCTestCase {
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

    private func makeClient(session: URLSessionProtocol) -> APIClient {
        APIClient(baseURL: URL(string: "https://example.com")!, session: session)
    }

    /// SwiftUI cancels the `.refreshable` task on re-render; URLSession surfaces that as
    /// URLError.cancelled. That is not a refresh failure and must not reach the user.
    @MainActor
    func testURLErrorCancelledIsNotSurfacedToTheUser() async {
        let viewModel = CardListViewModel(cardStore: CardStore(fileURL: tempURL))
        let client = makeClient(session: FailingURLSession(error: URLError(.cancelled)))

        await viewModel.fetchCards(using: client)

        XCTAssertNil(viewModel.errorMessage)
    }

    @MainActor
    func testCancellationErrorIsNotSurfacedToTheUser() async {
        let viewModel = CardListViewModel(cardStore: CardStore(fileURL: tempURL))
        let client = makeClient(session: FailingURLSession(error: CancellationError()))

        await viewModel.fetchCards(using: client)

        XCTAssertNil(viewModel.errorMessage)
    }

    /// A genuine network failure still has to be reported.
    @MainActor
    func testRealFailureIsSurfacedToTheUser() async {
        let viewModel = CardListViewModel(cardStore: CardStore(fileURL: tempURL))
        let client = makeClient(session: FailingURLSession(error: URLError(.timedOut)))

        await viewModel.fetchCards(using: client)

        XCTAssertEqual(viewModel.errorMessage, "Failed to refresh. Showing cached data.")
    }

    /// The refresh must survive cancellation of the task that started it — otherwise
    /// pull-to-refresh silently fetches nothing.
    @MainActor
    func testFetchCompletesEvenWhenTheCallingTaskIsCancelled() async {
        let json = Data(#"[{"id":1,"name":"Visa","updated_at":"2026-03-10T12:00:00.000Z"}]"#.utf8)
        let cardStore = CardStore(fileURL: tempURL)
        let viewModel = CardListViewModel(cardStore: cardStore)
        let client = makeClient(session: SlowURLSession(payload: json))

        let task = Task { await viewModel.fetchCards(using: client) }
        try? await Task.sleep(for: .milliseconds(5))
        task.cancel()
        await task.value

        XCTAssertEqual(cardStore.cards.map(\.name), ["Visa"])
        XCTAssertNil(viewModel.errorMessage)
    }
}
