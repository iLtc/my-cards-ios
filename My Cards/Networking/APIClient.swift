// My Cards/Networking/APIClient.swift
import Foundation

enum APIError: Error, Equatable {
    case httpError(Int)
    case decodingError
}

protocol URLSessionProtocol {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

extension URLSession: URLSessionProtocol {}

final class APIClient {
    private let baseURL: URL
    private let username: String?
    private let password: String?
    private let session: URLSessionProtocol

    init(
        baseURL: URL,
        username: String? = nil,
        password: String? = nil,
        session: URLSessionProtocol = URLSession.shared
    ) {
        self.baseURL = baseURL
        self.username = username
        self.password = password
        self.session = session
    }

    /// Creates an APIClient from the current UserDefaults/Keychain settings.
    /// Returns nil if no base URL has been configured.
    static func fromSettings() -> APIClient? {
        guard let urlString = UserDefaults.standard.string(forKey: "baseURL"),
              !urlString.isEmpty,
              let url = URL(string: urlString) else { return nil }
        let username = KeychainHelper.load(forKey: "username").flatMap { $0.isEmpty ? nil : $0 }
        let password = KeychainHelper.load(forKey: "password").flatMap { $0.isEmpty ? nil : $0 }
        return APIClient(baseURL: url, username: username, password: password)
    }

    private func makeRequest(path: String, method: String = "GET", body: Data? = nil) -> URLRequest {
        let url = baseURL.appending(path: path)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        if body != nil {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if let username, let password, !username.isEmpty {
            let token = Data("\(username):\(password)".utf8).base64EncodedString()
            request.setValue("Basic \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    func listCards() async throws -> [Card] {
        let request = makeRequest(path: "api/cards")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.httpError((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        guard let cards = try? Card.makeDecoder().decode([Card].self, from: data) else {
            throw APIError.decodingError
        }
        return cards
    }

    func createCard(name: String) async throws -> Card {
        let body = try JSONEncoder().encode(["name": name])
        let request = makeRequest(path: "api/cards", method: "POST", body: body)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.httpError(0)
        }
        if http.statusCode == 409 { throw APIError.httpError(409) }
        guard http.statusCode == 201 else { throw APIError.httpError(http.statusCode) }
        guard let card = try? Card.makeDecoder().decode(Card.self, from: data) else {
            throw APIError.decodingError
        }
        return card
    }

    func useCard(id: Int) async throws -> Card {
        let request = makeRequest(path: "api/cards/\(id)", method: "POST")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.httpError((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        guard let card = try? Card.makeDecoder().decode(Card.self, from: data) else {
            throw APIError.decodingError
        }
        return card
    }

    func deleteCard(id: Int) async throws {
        let request = makeRequest(path: "api/cards/\(id)", method: "DELETE")
        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 204 else {
            throw APIError.httpError((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
    }
}
