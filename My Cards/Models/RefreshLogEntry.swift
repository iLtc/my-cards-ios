// My Cards/Models/RefreshLogEntry.swift
import Foundation

enum RefreshTrigger: String, Codable {
    case pullToRefresh
    case appOpen
    case backgroundRefresh

    var displayName: String {
        switch self {
        case .pullToRefresh: "Pull to Refresh"
        case .appOpen: "App Opened"
        case .backgroundRefresh: "Background"
        }
    }
}

struct RefreshLogEntry: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let trigger: RefreshTrigger
    let success: Bool
}
