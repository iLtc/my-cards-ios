// My Cards/Background/BackgroundRefreshHandler.swift
import BackgroundTasks
import Foundation

enum BackgroundRefreshHandler {
    static let taskIdentifier = "io.iltc.mycards.refresh"

    /// Call once at app launch (before the first runloop iteration).
    static func register(cardStore: CardStore) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            handleTask(task as! BGAppRefreshTask, cardStore: cardStore)
        }
    }

    /// Schedule the next background refresh ~1 hour from now.
    static func scheduleNext() {
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    private static func handleTask(_ task: BGAppRefreshTask, cardStore: CardStore) {
        // Always schedule the next run before doing work
        scheduleNext()

        guard let client = APIClient.fromSettings() else {
            task.setTaskCompleted(success: false)
            return
        }

        let fetchTask = Task {
            do {
                let cards = try await client.listCards()
                await MainActor.run { cardStore.update(from: cards) }
                task.setTaskCompleted(success: true)
            } catch {
                task.setTaskCompleted(success: false)
            }
        }

        task.expirationHandler = {
            fetchTask.cancel()
            task.setTaskCompleted(success: false)
        }
    }
}
