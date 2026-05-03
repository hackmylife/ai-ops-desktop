import SwiftUI
import UserNotifications

@main
struct AIOpsDeskApp: App {
    // MARK: - Services
    private let store: TaskStore
    private let dispatchService: DispatchService
    private let notificationService: NotificationService
    private let urlRouter: URLRouter

    // Stale task timer
    @State private var staleCheckTimer: Timer?

    init() {
        // Set up persistence
        let appSupportURL = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!.appendingPathComponent("AIOpsDesk")

        let persistence = JSONTaskPersistence(directory: appSupportURL)
        let counterPersistence = JSONCounterPersistence(
            fileURL: appSupportURL.appendingPathComponent("counters.json")
        )

        let store = TaskStore(
            persistence: persistence,
            idGenerator: IDGenerator(
                persistence: counterPersistence,
                digits: 2
            )
        )

        let dispatchService = DispatchService(store: store)
        let notificationService = NotificationService()
        let urlRouter = URLRouter(
            store: store,
            notificationService: notificationService,
            dispatchService: dispatchService
        )

        self.store = store
        self.dispatchService = dispatchService
        self.notificationService = notificationService
        self.urlRouter = urlRouter

        // Wire up notification action callbacks
        notificationService.onOpenTask = { taskID in
            NotificationCenter.default.post(
                name: .openTask,
                object: nil,
                userInfo: ["taskID": taskID]
            )
        }

        notificationService.onMarkDone = { taskID in
            Task { @MainActor in
                try? store.updateStatus(taskID: taskID, status: .done, message: "Marked done from notification")
            }
        }

        notificationService.onSendInstruction = { taskID, text in
            Task { @MainActor in
                do {
                    let instruction = try store.addInstruction(
                        taskID: taskID,
                        text: text,
                        channel: .terminal
                    )
                    if let task = store.task(id: taskID) {
                        try await dispatchService.sendInstruction(instruction, to: task)
                    }
                } catch {
                    print("[App] Failed to send notification instruction: \(error)")
                }
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(dispatchService)
                .environmentObject(urlRouter)
                .onAppear {
                    // Request notification authorization
                    Task {
                        await notificationService.requestAuthorization()
                        notificationService.configureCategories()
                    }
                    // Start stale task checker
                    startStaleTaskChecker()
                }
                .onOpenURL { url in
                    urlRouter.handle(url: url)
                }
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(after: .newItem) {
                Button("New Task") {
                    NotificationCenter.default.post(name: .showNewTask, object: nil)
                }
                .keyboardShortcut("n", modifiers: .command)
            }
        }
    }

    // MARK: - Stale task checking

    private func startStaleTaskChecker() {
        // Check every 5 minutes
        staleCheckTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { _ in
            Task { @MainActor in
                checkStaleTasks()
            }
        }
    }

    @MainActor
    private func checkStaleTasks() {
        guard store.settings.enableLocalNotifications else { return }
        let thresholdMinutes = store.settings.staleRunningTaskMinutes
        let threshold = TimeInterval(thresholdMinutes * 60)
        let now = Date()

        for task in store.runningTasks {
            guard let startedAt = task.startedAt else { continue }
            if now.timeIntervalSince(startedAt) > threshold {
                // Check if we haven't notified recently (use lastKnownWindowHint as a simple flag)
                let staleKey = "stale-notified-\(task.id)"
                if UserDefaults.standard.object(forKey: staleKey) == nil {
                    notificationService.notifyStaleRunning(task: task)
                    UserDefaults.standard.set(now, forKey: staleKey)
                }
            }
        }
    }
}

// MARK: - Additional notification names

extension Notification.Name {
    static let showNewTask = Notification.Name("AIOpsDesk.showNewTask")
}
