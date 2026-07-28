// My Cards/Storage/WidgetSnapshot.swift
import Foundation

/// The contract between the app and the widget extension — the only data the
/// widgets display. Written by the app on every successful sync, read by the
/// widget timeline providers.
nonisolated struct WidgetSnapshot: Codable, Equatable {
    /// nil when the card list is empty.
    let firstCardName: String?
    let lastSyncDate: Date

    // Same ISO8601-with-fractional-seconds wire format as Card, duplicated so
    // the widget extension never has to compile the Card model.
    static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, enc in
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            var container = enc.singleValueContainer()
            try container.encode(formatter.string(from: date))
        }
        return encoder
    }

    static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { dec in
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let container = try dec.singleValueContainer()
            let str = try container.decode(String.self)
            guard let date = formatter.date(from: str) else {
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "Cannot parse date: \(str)"
                )
            }
            return date
        }
        return decoder
    }
}
