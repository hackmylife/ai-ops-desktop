import Foundation

protocol URLRouterProtocol {
    func handle(url: URL)
}

@MainActor
class URLRouter: ObservableObject, @preconcurrency URLRouterProtocol {
    private let store: TaskStore
    private let notificationService: NotificationService
    private let dispatchService: DispatchService

    init(store: TaskStore, notificationService: NotificationService, dispatchService: DispatchService) {
        self.store = store
        self.notificationService = notificationService
        self.dispatchService = dispatchService
    }

    func handle(url: URL) {
        guard store.settings.enableURLSchemeCallbacks else {
            print("[URLRouter] URL scheme callbacks are disabled. Ignoring: \(url)")
            return
        }

        guard url.scheme?.lowercased() == "aiopsdesk" else { return }

        let host = url.host ?? ""
        let params = queryParameters(from: url)

        switch host {
        case "task-awaiting":
            handleTaskAwaiting(params: params)
        case "task-done":
            handleTaskDone(params: params)
        case "task-failed":
            handleTaskFailed(params: params)
        case "task-log":
            handleTaskLog(params: params)
        case "task-open":
            handleTaskOpen(params: params)
        case "task-instruction":
            handleTaskInstruction(params: params)
        case "task-pause":
            handleTaskPause(params: params)
        case "task-cancel":
            handleTaskCancel(params: params)
        case "create":
            handleCreate(params: params)
        default:
            print("[URLRouter] Unknown endpoint: \(host)")
        }
    }

    // MARK: - Endpoint handlers

    private func handleTaskAwaiting(params: [String: String]) {
        guard let taskID = params["id"], !taskID.isEmpty else { return }
        let message = params["message"] ?? ""

        guard let task = store.task(id: taskID) else {
            recordUnknownTaskError(taskID: taskID, endpoint: "task-awaiting")
            return
        }

        try? store.updateStatus(taskID: taskID, status: .awaitingInput, message: message)

        if store.settings.enableLocalNotifications {
            let refreshedTask = store.task(id: taskID) ?? task
            notificationService.notifyAwaitingInput(task: refreshedTask, message: message)
        }
    }

    private func handleTaskDone(params: [String: String]) {
        guard let taskID = params["id"], !taskID.isEmpty else { return }
        let message = params["message"] ?? ""
        let exitCode = params["exitCode"] ?? "0"

        guard let task = store.task(id: taskID) else {
            recordUnknownTaskError(taskID: taskID, endpoint: "task-done")
            return
        }

        let fullMessage = message.isEmpty ? "Completed (exit code: \(exitCode))" : "\(message) (exit code: \(exitCode))"
        try? store.updateStatus(taskID: taskID, status: .done, message: fullMessage)

        let event = TaskEvent(
            taskID: taskID,
            level: .success,
            type: .externalCallback,
            message: "task-done callback received. Exit code: \(exitCode). \(message)",
            source: .urlScheme
        )
        try? store.addEvent(taskID: taskID, event: event)

        if store.settings.enableLocalNotifications {
            let refreshedTask = store.task(id: taskID) ?? task
            notificationService.notifyDone(task: refreshedTask, message: fullMessage)
        }
    }

    private func handleTaskFailed(params: [String: String]) {
        guard let taskID = params["id"], !taskID.isEmpty else { return }
        let message = params["message"] ?? ""
        let exitCode = params["exitCode"] ?? "1"

        guard let task = store.task(id: taskID) else {
            recordUnknownTaskError(taskID: taskID, endpoint: "task-failed")
            return
        }

        let fullMessage = message.isEmpty ? "Failed (exit code: \(exitCode))" : "\(message) (exit code: \(exitCode))"
        try? store.updateStatus(taskID: taskID, status: .failed, message: fullMessage)

        let event = TaskEvent(
            taskID: taskID,
            level: .error,
            type: .externalCallback,
            message: "task-failed callback received. Exit code: \(exitCode). \(message)",
            source: .urlScheme
        )
        try? store.addEvent(taskID: taskID, event: event)

        if store.settings.enableLocalNotifications {
            let refreshedTask = store.task(id: taskID) ?? task
            notificationService.notifyFailed(task: refreshedTask, message: fullMessage)
        }
    }

    private func handleTaskLog(params: [String: String]) {
        guard let taskID = params["id"], !taskID.isEmpty else { return }
        let message = params["message"] ?? ""
        let levelStr = params["level"] ?? "info"
        let level = EventLevel(rawValue: levelStr) ?? .info

        guard store.task(id: taskID) != nil else {
            recordUnknownTaskError(taskID: taskID, endpoint: "task-log")
            return
        }

        let event = TaskEvent(
            taskID: taskID,
            level: level,
            type: .externalCallback,
            message: message,
            source: .urlScheme
        )
        try? store.addEvent(taskID: taskID, event: event)

        // If level is error, optionally send notification
        if level == .error && store.settings.enableLocalNotifications {
            if let task = store.task(id: taskID) {
                notificationService.notifyFailed(task: task, message: message)
            }
        }
    }

    private func handleTaskOpen(params: [String: String]) {
        guard let taskID = params["id"], !taskID.isEmpty else { return }
        // Post notification to bring app to front and select task
        NotificationCenter.default.post(
            name: .openTask,
            object: nil,
            userInfo: ["taskID": taskID]
        )
    }

    private func handleTaskInstruction(params: [String: String]) {
        guard let taskID = params["id"], !taskID.isEmpty else { return }
        let text = params["text"] ?? ""

        guard store.task(id: taskID) != nil else {
            recordUnknownTaskError(taskID: taskID, endpoint: "task-instruction")
            return
        }

        guard !text.isEmpty else { return }

        do {
            let instruction = try store.addInstruction(taskID: taskID, text: text, channel: .terminal)
            if let task = store.task(id: taskID) {
                Task {
                    try? await dispatchService.sendInstruction(instruction, to: task)
                }
            }
        } catch {
            print("[URLRouter] Failed to add instruction: \(error)")
        }
    }

    private func handleTaskPause(params: [String: String]) {
        guard let taskID = params["id"], !taskID.isEmpty else { return }
        guard store.task(id: taskID) != nil else {
            recordUnknownTaskError(taskID: taskID, endpoint: "task-pause")
            return
        }
        try? store.updateStatus(taskID: taskID, status: .paused, message: "Paused via URL scheme")
    }

    private func handleTaskCancel(params: [String: String]) {
        guard let taskID = params["id"], !taskID.isEmpty else { return }
        guard store.task(id: taskID) != nil else {
            recordUnknownTaskError(taskID: taskID, endpoint: "task-cancel")
            return
        }
        try? store.updateStatus(taskID: taskID, status: .cancelled, message: "Cancelled via URL scheme")
    }

    private func handleCreate(params: [String: String]) {
        // Optional endpoint - only creates task, does not auto-dispatch or execute commands
        let title = params["title"] ?? "Untitled"
        let kindStr = params["kind"] ?? ""
        let kind: TaskKind = TaskKind.allCases.first { $0.rawValue.lowercased() == kindStr.lowercased() }
            ?? TaskKind.allCases.first { $0.displayName.lowercased() == kindStr.lowercased() }
            ?? .other

        let input = CreateTaskInput(
            kind: kind,
            title: title,
            goal: params["goal"] ?? "",
            doneCriteria: params["doneCriteria"] ?? "",
            notes: params["notes"] ?? "",
            workingDirectory: params["directory"],
            terminalCommand: nil,  // Do NOT auto-execute commands from URL scheme
            chromeURL: params["url"]
        )

        do {
            _ = try store.createTask(input: input)
        } catch {
            print("[URLRouter] Failed to create task: \(error)")
        }
    }

    // MARK: - Helpers

    private func recordUnknownTaskError(taskID: String, endpoint: String) {
        print("[URLRouter] Unknown task ID '\(taskID)' for endpoint '\(endpoint)'")
        // Post an app-level notification
        NotificationCenter.default.post(
            name: .urlSchemeError,
            object: nil,
            userInfo: ["taskID": taskID, "endpoint": endpoint]
        )
    }

    private func queryParameters(from url: URL) -> [String: String] {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = components.queryItems else {
            return [:]
        }
        var params: [String: String] = [:]
        for item in items {
            params[item.name] = item.value?.removingPercentEncoding ?? item.value ?? ""
        }
        return params
    }
}

// MARK: - Notification names

extension Notification.Name {
    static let openTask = Notification.Name("AIOpsDesk.openTask")
    static let urlSchemeError = Notification.Name("AIOpsDesk.urlSchemeError")
}
