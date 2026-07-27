// My Cards/ViewModels/SettingsViewModel.swift
import Foundation
import Observation

@Observable
final class SettingsViewModel {
    var baseURL: String
    var username: String
    var password: String

    init() {
        baseURL = UserDefaults.standard.string(forKey: "baseURL") ?? ""
        username = KeychainHelper.load(forKey: "username") ?? ""
        password = KeychainHelper.load(forKey: "password") ?? ""
    }

    var isSaveEnabled: Bool {
        let trimmed = baseURL.trimmingCharacters(in: .whitespaces)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme,
              (scheme == "http" || scheme == "https"),
              url.host != nil else { return false }
        return true
    }

    func save() {
        let trimmed = baseURL.trimmingCharacters(in: .whitespaces)
        baseURL = trimmed
        UserDefaults.standard.set(trimmed, forKey: "baseURL")
        KeychainHelper.save(username, forKey: "username")
        KeychainHelper.save(password, forKey: "password")
    }
}
