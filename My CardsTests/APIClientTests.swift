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
        let base64Part = String(authHeader!.dropFirst(6))
        let decoded = try XCTUnwrap(Data(base64Encoded: base64Part).flatMap { String(data: $0, encoding: .utf8) })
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

    func testUseCardBuildsCorrectURLAndMethod() async throws {
        let json = """
        {"id":1,"name":"Visa","updated_at":"2026-03-10T12:00:00.000000Z"}
        """.data(using: .utf8)!
        mockSession.stubbedData = json

        _ = try await client.useCard(id: 42)

        XCTAssertEqual(mockSession.lastRequest?.url?.path, "/api/cards/42")
        XCTAssertEqual(mockSession.lastRequest?.httpMethod, "POST")
        XCTAssertNil(mockSession.lastRequest?.httpBody)
    }

    func testUseCardThrowsOnNon200() async {
        mockSession.stubbedStatusCode = 500

        await XCTAssertThrowsErrorAsync(try await client.useCard(id: 1)) { error in
            XCTAssertEqual(error as? APIError, APIError.httpError(500))
        }
    }

    func testCreateCardBuildsCorrectRequest() async throws {
        let json = """
        {"id":3,"name":"Chase","updated_at":"2026-04-01T08:00:00.000000Z"}
        """.data(using: .utf8)!
        mockSession.stubbedStatusCode = 201
        mockSession.stubbedData = json

        _ = try await client.createCard(name: "Chase")

        XCTAssertEqual(mockSession.lastRequest?.url?.path, "/api/cards")
        XCTAssertEqual(mockSession.lastRequest?.httpMethod, "POST")
        XCTAssertEqual(mockSession.lastRequest?.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try XCTUnwrap(mockSession.lastRequest?.httpBody)
        let decoded = try JSONDecoder().decode([String: String].self, from: body)
        XCTAssertEqual(decoded["name"], "Chase")
    }

    func testListCardsThrowsDecodingErrorOnMalformedJSON() async {
        mockSession.stubbedData = "not json".data(using: .utf8)!

        await XCTAssertThrowsErrorAsync(try await client.listCards()) { error in
            XCTAssertEqual(error as? APIError, APIError.decodingError)
        }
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
