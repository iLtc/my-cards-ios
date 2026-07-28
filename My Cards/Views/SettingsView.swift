// My Cards/Views/SettingsView.swift
import SwiftUI

struct SettingsView: View {
    let refreshLog: RefreshLogStore

    @State private var viewModel = SettingsViewModel()
    @Environment(\.dismiss) private var dismiss
    // Hide back button until a URL is saved (first-launch scenario)
    @AppStorage("baseURL") private var savedBaseURL: String = ""

    var body: some View {
        Form {
            Section("Server") {
                TextField("Base URL", text: $viewModel.baseURL)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            Section("Authentication (optional)") {
                TextField("Username", text: $viewModel.username)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                SecureField("Password", text: $viewModel.password)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            Section("Diagnostics") {
                NavigationLink("Refresh Log") {
                    RefreshLogView(store: refreshLog)
                }
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(savedBaseURL.isEmpty)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    viewModel.save()
                    dismiss()
                }
                .disabled(!viewModel.isSaveEnabled)
            }
        }
    }
}
