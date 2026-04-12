// My Cards/Views/AddCardSheet.swift
import SwiftUI

struct AddCardSheet: View {
    @Environment(\.dismiss) private var dismiss
    let client: APIClient
    let onAdded: () async -> Void

    @State private var name = ""
    @State private var isLoading = false
    @State private var alertMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Card Name", text: $name)
                }
            }
            .navigationTitle("Add Card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isLoading {
                        ProgressView()
                    } else {
                        Button("Add") { Task { await submit() } }
                            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
        }
        .alert(
            "Error",
            isPresented: Binding(get: { alertMessage != nil }, set: { if !$0 { alertMessage = nil } }),
            presenting: alertMessage
        ) { _ in
            Button("OK") {}
        } message: { message in
            Text(message)
        }
    }

    @MainActor
    private func submit() async {
        isLoading = true
        defer { isLoading = false }
        do {
            _ = try await client.createCard(name: name.trimmingCharacters(in: .whitespaces))
            await onAdded()
            dismiss()
        } catch APIError.httpError(409) {
            alertMessage = "A card named \"\(name)\" already exists."
        } catch {
            alertMessage = "Failed to add card. Please try again."
        }
    }
}
