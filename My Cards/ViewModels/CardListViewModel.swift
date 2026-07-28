// My Cards/ViewModels/CardListViewModel.swift
import Foundation
import Observation

@MainActor
@Observable
final class CardListViewModel {
    var isLoading = false
    var errorMessage: String?
    private(set) var lastFetchDate: Date?

    private let cardStore: CardStore
    private let refreshLog: RefreshLogStore

    var cards: [Card] { cardStore.cards }

    init(cardStore: CardStore, refreshLog: RefreshLogStore) {
        self.cardStore = cardStore
        self.refreshLog = refreshLog
    }

    /// Pass a `trigger` only for user-visible refresh events (pull-to-refresh, app open);
    /// nil skips logging, e.g. for the follow-up fetch after a mutation.
    func fetchCards(using client: APIClient, trigger: RefreshTrigger? = nil) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            // SwiftUI cancels the `.refreshable` task when the view re-renders mid-refresh.
            // Run the request unstructured so it outlives that cancellation.
            let cards = try await Task { try await client.listCards() }.value
            cardStore.update(from: cards)
            lastFetchDate = Date()
            if let trigger { refreshLog.append(trigger: trigger, success: true) }
        } catch is CancellationError {
            // Not a failure — nothing to report.
        } catch let error as URLError where error.code == .cancelled {
            // Same, as surfaced by URLSession.
        } catch {
            errorMessage = "Failed to refresh. Showing cached data."
            if let trigger { refreshLog.append(trigger: trigger, success: false) }
        }
    }

    func useCard(_ card: Card, using client: APIClient) async {
        do {
            // Discard the returned card; a full refresh follows to sync the entire list.
            _ = try await client.useCard(id: card.id)
            await fetchCards(using: client)
        } catch {
            errorMessage = "Failed to use card. Please try again."
        }
    }

    func deleteCard(_ card: Card, using client: APIClient) async {
        do {
            try await client.deleteCard(id: card.id)
            await fetchCards(using: client)
        } catch {
            errorMessage = "Failed to delete card. Please try again."
        }
    }

    /// Fetches only if the last fetch was more than 2 hours ago.
    func refreshIfStale(using client: APIClient) async {
        guard let last = lastFetchDate,
              Date().timeIntervalSince(last) > 2 * 3600 else { return }
        await fetchCards(using: client, trigger: .appOpen)
    }
}
