// My Cards/Storage/CardStore.swift
import Foundation
import Observation

@Observable
final class CardStore {
    var cards: [Card] = []
    private let fileURL: URL

    init(fileURL: URL = CardStore.defaultFileURL) {
        self.fileURL = fileURL
        cards = Self.load(from: fileURL)
    }

    static var defaultFileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("cards.json")
    }

    func update(from serverCards: [Card]) {
        cards = serverCards
        Self.persist(serverCards, to: fileURL)
    }

    private static func persist(_ cards: [Card], to url: URL) {
        guard let data = try? Card.makeEncoder().encode(cards) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private static func load(from url: URL) -> [Card] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? Card.makeDecoder().decode([Card].self, from: data)) ?? []
    }
}
