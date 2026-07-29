// My Cards/Background/BackgroundRefreshHandler.swift
import BackgroundTasks
import Foundation

enum BackgroundRefreshHandler {
    static let taskIdentifier = "io.iltc.mycards.refresh"

    /// Call once at app launch (before the first runloop iteration).
    static func register(cardStore: CardStore, refreshLog: RefreshLogStore) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            handleTask(task as! BGAppRefreshTask, cardStore: cardStore, refreshLog: refreshLog)
        }
    }

    /// Schedule the next background refresh ~1 hour from now.
    static func scheduleNext() {
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    private static func handleTask(_ task: BGAppRefreshTask, cardStore: CardStore, refreshLog: RefreshLogStore) {
        // Always schedule the next run before doing work
        scheduleNext()

        guard let client = APIClient.fromSettings() else {
            Task { @MainActor in
                refreshLog.append(trigger: .backgroundRefresh, success: false)
                await refreshLog.flushPendingWrites()
                task.setTaskCompleted(success: false)
            }
            return
        }

        let fetchTask = Task {
            let success = await performRefresh(client: client, cardStore: cardStore, refreshLog: refreshLog)
            task.setTaskCompleted(success: success)
        }

        task.expirationHandler = {
            fetchTask.cancel()
        }
    }

    /// Fetches, updates the store (which publishes the widget snapshot), and logs the
    /// outcome. Everything must be on disk when this returns — the process can be
    /// suspended as soon as the task is completed.
    static func performRefresh(client: APIClient, cardStore: CardStore, refreshLog: RefreshLogStore) async -> Bool {
        do {
            let cards = try await client.listCards()
            await MainActor.run { cardStore.update(from: cards) }
            await MainActor.run { refreshLog.append(trigger: .backgroundRefresh, success: true) }
            await cardStore.flushPendingWrites()
            await refreshLog.flushPendingWrites()
            return true
        } catch {
            await MainActor.run { refreshLog.append(trigger: .backgroundRefresh, success: false) }
            await refreshLog.flushPendingWrites()
            return false
        }
    }
}
