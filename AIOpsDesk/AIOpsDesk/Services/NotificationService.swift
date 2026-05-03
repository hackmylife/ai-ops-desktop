import Foundation
import UserNotifications

protocol NotificationServiceProtocol {
    func requestAuthorization() async
    func configureCategories()
    func notifyAwaitingInput(task: AITask, message: String)
    func notifyDone(task: AITask, message: String)
    func notifyFailed(task: AITask, message: String)
    func notifyStaleRunning(task: AITask)
}

// Notification category identifiers
enum NotificationCategory {
    static let taskAttention = "TASK_ATTENTION"
    static let taskDone = "TASK_DONE"
    static let taskFailed = "TASK_FAILED"
}

// Notification action identifiers
enum NotificationAction {
    static let openTask = "OPEN_TASK"
    static let markDone = "MARK_DONE"
    static let sendInstruction = "SEND_INSTRUCTION"
}

// UserInfo keys
enum NotificationUserInfoKey {
    static let taskID = "taskID"
    static let eventType = "eventType"
}

class NotificationService: NSObject, NotificationServiceProtocol, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()

    // Callback for handling notification actions
    var onOpenTask: ((String) -> Void)?
    var onMarkDone: ((String) -> Void)?
    var onSendInstruction: ((String, String) -> Void)?  // taskID, text

    override init() {
        super.init()
        center.delegate = self
    }

    // MARK: - Authorization

    func requestAuthorization() async {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            if granted {
                configureCategories()
            }
        } catch {
            print("[NotificationService] Authorization failed: \(error)")
        }
    }

    // MARK: - Category configuration

    func configureCategories() {
        let openAction = UNNotificationAction(
            identifier: NotificationAction.openTask,
            title: "Open",
            options: [.foreground]
        )

        let doneAction = UNNotificationAction(
            identifier: NotificationAction.markDone,
            title: "Done",
            options: []
        )

        let replyAction = UNTextInputNotificationAction(
            identifier: NotificationAction.sendInstruction,
            title: "Send Instruction",
            options: [.foreground],
            textInputButtonTitle: "Send",
            textInputPlaceholder: "Instruction to AI task"
        )

        let attentionCategory = UNNotificationCategory(
            identifier: NotificationCategory.taskAttention,
            actions: [openAction, replyAction, doneAction],
            intentIdentifiers: [],
            options: []
        )

        let doneCategory = UNNotificationCategory(
            identifier: NotificationCategory.taskDone,
            actions: [openAction],
            intentIdentifiers: [],
            options: []
        )

        let failedCategory = UNNotificationCategory(
            identifier: NotificationCategory.taskFailed,
            actions: [openAction, doneAction],
            intentIdentifiers: [],
            options: []
        )

        center.setNotificationCategories([attentionCategory, doneCategory, failedCategory])
    }

    // MARK: - Send notifications

    func notifyAwaitingInput(task: AITask, message: String) {
        send(
            identifier: "awaiting-\(task.id)-\(Date().timeIntervalSince1970)",
            title: "[\(task.id)] Awaiting Input",
            body: message.isEmpty ? task.title : message,
            categoryIdentifier: NotificationCategory.taskAttention,
            userInfo: [
                NotificationUserInfoKey.taskID: task.id,
                NotificationUserInfoKey.eventType: "awaitingInput"
            ]
        )
    }

    func notifyDone(task: AITask, message: String) {
        send(
            identifier: "done-\(task.id)-\(Date().timeIntervalSince1970)",
            title: "[\(task.id)] Completed",
            body: message.isEmpty ? task.title : message,
            categoryIdentifier: NotificationCategory.taskDone,
            userInfo: [
                NotificationUserInfoKey.taskID: task.id,
                NotificationUserInfoKey.eventType: "done"
            ]
        )
    }

    func notifyFailed(task: AITask, message: String) {
        send(
            identifier: "failed-\(task.id)-\(Date().timeIntervalSince1970)",
            title: "[\(task.id)] Failed",
            body: message.isEmpty ? task.title : message,
            categoryIdentifier: NotificationCategory.taskFailed,
            userInfo: [
                NotificationUserInfoKey.taskID: task.id,
                NotificationUserInfoKey.eventType: "failed"
            ]
        )
    }

    func notifyStaleRunning(task: AITask) {
        send(
            identifier: "stale-\(task.id)-\(Date().timeIntervalSince1970)",
            title: "[\(task.id)] Still Running",
            body: "Task has been running for a while. Check status.",
            categoryIdentifier: NotificationCategory.taskAttention,
            userInfo: [
                NotificationUserInfoKey.taskID: task.id,
                NotificationUserInfoKey.eventType: "staleRunning"
            ]
        )
    }

    // MARK: - Private helpers

    private func send(
        identifier: String,
        title: String,
        body: String,
        categoryIdentifier: String,
        userInfo: [String: Any]
    ) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.categoryIdentifier = categoryIdentifier
        content.userInfo = userInfo
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: nil  // deliver immediately
        )

        center.add(request) { error in
            if let error = error {
                print("[NotificationService] Failed to send notification: \(error)")
            }
        }
    }

    // MARK: - UNUserNotificationCenterDelegate

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let taskID = userInfo[NotificationUserInfoKey.taskID] as? String ?? ""

        switch response.actionIdentifier {
        case NotificationAction.openTask, UNNotificationDefaultActionIdentifier:
            onOpenTask?(taskID)

        case NotificationAction.markDone:
            onMarkDone?(taskID)

        case NotificationAction.sendInstruction:
            if let textResponse = response as? UNTextInputNotificationResponse {
                onSendInstruction?(taskID, textResponse.userText)
            }

        default:
            break
        }

        completionHandler()
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show notifications even when app is in foreground
        completionHandler([.banner, .sound])
    }
}
