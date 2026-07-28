// My Cards/Views/RefreshLogView.swift
import SwiftUI

struct RefreshLogView: View {
    let store: RefreshLogStore
    @State private var showClearConfirmation = false

    var body: some View {
        Group {
            if store.entries.isEmpty {
                ContentUnavailableView(
                    "No Refresh Events",
                    systemImage: "arrow.clockwise",
                    description: Text("Refresh events will appear here as they happen.")
                )
            } else {
                List(store.entries.reversed()) { entry in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.trigger.displayName)
                                .font(.headline)
                            Text(entry.date.formatted(date: .abbreviated, time: .standard))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: entry.success ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(entry.success ? Color.green : Color.red)
                    }
                }
            }
        }
        .navigationTitle("Refresh Log")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Clear") { showClearConfirmation = true }
                    .disabled(store.entries.isEmpty)
            }
        }
        .alert("Clear all logs?", isPresented: $showClearConfirmation) {
            Button("Clear", role: .destructive) { store.clear() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will delete all recorded refresh events.")
        }
    }
}
