// My Cards/My_CardsApp.swift
import SwiftUI

@main
struct My_CardsApp: App {
    @State private var cardStore = CardStore()
    @State private var refreshLog = RefreshLogStore()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                CardListView(cardStore: cardStore, refreshLog: refreshLog)
            }
            .task {
                BackgroundRefreshHandler.register(cardStore: cardStore, refreshLog: refreshLog)
                BackgroundRefreshHandler.scheduleNext()
            }
        }
    }
}
