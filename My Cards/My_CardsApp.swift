// My Cards/My_CardsApp.swift
import SwiftUI

@main
struct My_CardsApp: App {
    @State private var cardStore = CardStore()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                CardListView(cardStore: cardStore)
            }
            .task {
                BackgroundRefreshHandler.register(cardStore: cardStore)
                BackgroundRefreshHandler.scheduleNext()
            }
        }
    }
}
