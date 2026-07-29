// My Cards/My_CardsApp.swift
import SwiftUI

@main
struct My_CardsApp: App {
    @State private var cardStore: CardStore
    @State private var refreshLog: RefreshLogStore

    init() {
        let cardStore = CardStore()
        let refreshLog = RefreshLogStore()
        _cardStore = State(initialValue: cardStore)
        _refreshLog = State(initialValue: refreshLog)
        // BGTaskScheduler requires launch handlers to be registered before the app
        // finishes launching. When iOS cold-launches the app in the background to run
        // the refresh task, no view ever appears, so a `.task` on the root view is too
        // late — the handler must be registered here.
        BackgroundRefreshHandler.register(cardStore: cardStore, refreshLog: refreshLog)
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                CardListView(cardStore: cardStore, refreshLog: refreshLog)
            }
            .task {
                BackgroundRefreshHandler.scheduleNext()
            }
        }
    }
}
