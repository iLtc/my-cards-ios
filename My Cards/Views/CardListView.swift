// My Cards/Views/CardListView.swift
import SwiftUI

struct CardListView: View {
    let cardStore: CardStore
    let refreshLog: RefreshLogStore

    @State private var viewModel: CardListViewModel
    @State private var showAddSheet = false
    @State private var showSettings = false
    @State private var hasHandledLaunch = false
    @AppStorage("baseURL") private var baseURL: String = ""
    @Environment(\.scenePhase) private var scenePhase

    init(cardStore: CardStore, refreshLog: RefreshLogStore) {
        self.cardStore = cardStore
        self.refreshLog = refreshLog
        _viewModel = State(wrappedValue: CardListViewModel(cardStore: cardStore, refreshLog: refreshLog))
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
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .move(edge: .top)),
                            removal: .opacity.combined(with: .scale(scale: 0.8))
                        ))
                    }
                }
            }
            .padding()
        }
        .animation(.spring(duration: 0.4), value: viewModel.cards)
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
            if let c = client { await viewModel.fetchCards(using: c, trigger: .pullToRefresh) }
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
        // Keyed on baseURL so saving a URL in Settings re-runs this instead of
        // needing a second fetch trigger in onAppear.
        .task(id: baseURL) {
            // First-launch: push Settings if no URL configured
            if baseURL.isEmpty {
                showSettings = true
                return
            }
            guard let c = client else { return }
            if hasHandledLaunch {
                // Base URL changed in Settings — the cache belongs to the old
                // server, so fetch regardless of staleness. Not a refresh event.
                await viewModel.fetchCards(using: c)
            } else {
                hasHandledLaunch = true
                await viewModel.refreshIfStale(using: c)
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                // A background refresh may have updated the snapshot while its own
                // reload request was throttled; foreground reloads always land.
                cardStore.requestWidgetReload()
                if let c = client {
                    Task { await viewModel.refreshIfStale(using: c) }
                }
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
            SettingsView(refreshLog: refreshLog)
        }
    }
}
