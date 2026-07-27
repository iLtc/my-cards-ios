// My Cards/Views/CardRowView.swift
import SwiftUI

struct CardRowView: View {
    let card: Card
    let onUse: () async -> Void
    let onDelete: () async -> Void

    @State private var showUseAlert = false
    @State private var showDeleteAlert = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(card.name)
                .font(.headline)
            Text("Last used: \(card.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                Button("Use Card") { showUseAlert = true }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)
                Button("Delete") { showDeleteAlert = true }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .alert("Use \(card.name)?", isPresented: $showUseAlert) {
            Button("Use Card") { Task { await onUse() } }
                .keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This card will be moved to the end of the queue.")
        }
        .alert("Delete \(card.name)?", isPresented: $showDeleteAlert) {
            Button("Delete", role: .destructive) { Task { await onDelete() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This action cannot be undone.")
        }
    }
}
