// My CardsTests/APIClientTests.swift
import XCTest
@testable import My_Cards

// MARK: - Mock URLSession

final class MockURLSession: URLSessionProtocol {
    var stubbedData: Data = Data()
    var stubbedStatusCode: Int = 200
    var lastRequest: URLRequest?

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        lastRequest = request
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: stubbedStatusCode,
            httpVersion: nil,
            headerFields: nil
        )!
        return (stubbedData, response)
    }
}

// MARK: - Tests

final class APIClientTests: XCTestCase {
    var mockSession: MockURLSession!
    var client: APIClient!

    override func setUp() {
        super.setUp()
        mockSession = MockURLSession()
        client = APIClient(
            baseURL: URL(string: "http://localhost:8000")!,
            session: mockSession
        )
    }

    func testListCardsInjectsNoAuthWhenCredentialsMissing() async throws {
        let json = """
        [{"id":1,"name":"Visa","updated_at":"2026-03-10T12:00:00.000000Z"}]
        """.data(using: .utf8)!
        mockSession.stubbedData = json

        let cards = try await client.listCards()

        XCTAssertEqual(cards.count, 1)
        XCTAssertNil(mockSession.lastRequest?.value(forHTTPHeaderField: "Authorization"))
    }

    func testListCardsInjectsBasicAuthWhenCredentialsSet() async throws {
        let authedClient = APIClient(
            baseURL: URL(string: "http://localhost:8000")!,
            username: "alan",
            password: "secret",
            session: mockSession
        )
        let json = """
        [{"id":1,"name":"Visa","updated_at":"2026-03-10T12:00:00.000000Z"}]
        """.data(using: .utf8)!
        mockSession.stubbedData = json

        _ = try await authedClient.listCards()

        let authHeader = mockSession.lastRequest?.value(forHTTPHeaderField: "Authorization")
        XCTAssertNotNil(authHeader)
        XCTAssertTrue(authHeader!.hasPrefix("Basic "))
        let decoded = String(data: Data(base64Encoded: String(authHeader!.dropFirst(6)))!, encoding: .utf8)
        XCTAssertEqual(decoded, "alan:secret")
    }

    func testListCardsThrowsOnNon200() async {
        mockSession.stubbedStatusCode = 401
        mockSession.stubbedData = Data()

        await XCTAssertThrowsErrorAsync(try await client.listCards()) { error in
            XCTAssertEqual(error as? APIError, APIError.httpError(401))
        }
    }

    func testCreateCardThrowsOn409() async {
        mockSession.stubbedStatusCode = 409

        await XCTAssertThrowsErrorAsync(try await client.createCard(name: "Visa")) { error in
            XCTAssertEqual(error as? APIError, APIError.httpError(409))
        }
    }

    func testDeleteCardThrowsOnNon204() async {
        mockSession.stubbedStatusCode = 404

        await XCTAssertThrowsErrorAsync(try await client.deleteCard(id: 1)) { error in
            XCTAssertEqual(error as? APIError, APIError.httpError(404))
        }
    }

    func testListCardsBuildsCorrectURL() async throws {
        let json = "[]".data(using: .utf8)!
        mockSession.stubbedData = json

        _ = try await client.listCards()

        XCTAssertEqual(mockSession.lastRequest?.url?.path, "/api/cards")
        XCTAssertEqual(mockSession.lastRequest?.httpMethod, "GET")
    }
}

// MARK: - Async test helper

func XCTAssertThrowsErrorAsync<T>(
    _ expression: @autoclosure () async throws -> T,
    _ message: String = "",
    file: StaticString = #filePath,
    line: UInt = #line,
    _ errorHandler: (Error) -> Void = { _ in }
) async {
    do {
        _ = try await expression()
        XCTFail("Expected error but none thrown. \(message)", file: file, line: line)
    } catch {
        errorHandler(error)
    }
}
