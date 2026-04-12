// My Cards/Views/CardListView.swift
import SwiftUI

struct CardListView: View {
    let cardStore: CardStore

    @State private var viewModel: CardListViewModel
    @State private var showAddSheet = false
    @State private var showSettings = false
    @AppStorage("baseURL") private var baseURL: String = ""

    init(cardStore: CardStore) {
        self.cardStore = cardStore
        _viewModel = State(wrappedValue: CardListViewModel(cardStore: cardStore))
    }

    private var client: APIClient? { APIClient.fromSettings() }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                if viewModel.cards.isEmpty && !viewModel.isLoading {
                    ContentUnavailableView(
                        "No Cards",
                        systemImage: "creditcard",
                        description: Text("Tap + to add your first card.")
                    )
                    .padding(.top, 80)
                } else {
                    ForEach(viewModel.cards) { card in
                        CardRowView(
                            card: card,
                            onUse: {
                                if let c = client {
                                    await viewModel.useCard(card, using: c)
                                }
                            },
                            onDelete: {
                                if let c = client {
                                    await viewModel.deleteCard(card, using: c)
                                }
                            }
                        )
                    }
                }
            }
            .padding()
        }
        .navigationTitle("My Cards")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showSettings = true } label: {
                    Image(systemName: "gear")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddSheet = true } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .refreshable {
            if let c = client { await viewModel.fetchCards(using: c) }
        }
        .overlay(alignment: .top) {
            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.subheadline)
                    .padding(10)
                    .background(Color.red.opacity(0.85))
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .padding(.horizontal)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeInOut, value: viewModel.errorMessage)
        .overlay {
            if viewModel.isLoading && viewModel.cards.isEmpty {
                ProgressView()
            }
        }
        .task {
            // First-launch: push Settings if no URL configured
            if baseURL.isEmpty {
                showSettings = true
                return
            }
            if let c = client { await viewModel.fetchCards(using: c) }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task { if let c = client { await viewModel.refreshIfStale(using: c) } }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            if let c = client {
                AddCardSheet(client: c) {
                    await viewModel.fetchCards(using: c)
                }
            }
        }
        .navigationDestination(isPresented: $showSettings) {
            SettingsView()
        }
        // After returning from Settings, re-fetch if we now have a URL
        .onAppear {
            if !baseURL.isEmpty, viewModel.lastFetchDate == nil {
                Task { if let c = client { await viewModel.fetchCards(using: c) } }
            }
        }
    }

    @Environment(\.scenePhase) private var scenePhase
}
