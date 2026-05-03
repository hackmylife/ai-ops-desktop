import Foundation
import Combine

protocol TaskStoreProtocol {
    func createTask(input: CreateTaskInput) throws -> AITask
    func updateTask(_ task: AITask) throws
    func deleteTask(id: String) throws
    func task(id: String) -> AITask?
    func addEvent(taskID: String, event: TaskEvent) throws
    func addInstruction(taskID: String, text: String, channel: InstructionChannel) throws -> TaskInstruction
    func updateStatus(taskID: String, status: TaskStatus, message: String?) throws
}

@MainActor
class TaskStore: ObservableObject, @preconcurrency TaskStoreProtocol {
    @Published private(set) var tasks: [AITask] = []
    @Published private(set) var settings: AppSettings = .default

    private let persistence: TaskPersistenceProtocol
    private let idGenerator: IDGeneratorProtocol

    init(persistence: TaskPersistenceProtocol, idGenerator: IDGeneratorProtocol) {
        self.persistence = persistence
        self.idGenerator = idGenerator
        load()
    }

    // MARK: - Load / Save

    private func load() {
        do {
            tasks = try persistence.loadTasks()
            settings = try persistence.loadSettings()
        } catch {
            addSystemEvent("Failed to load data: \(error.localizedDescription)")
        }
    }

    private func saveTasks() {
        do {
            try persistence.saveTasks(tasks)
        } catch {
            addSystemEvent("Failed to save tasks: \(error.localizedDescription)")
        }
    }

    private func saveSettings() {
        do {
            try persistence.saveSettings(settings)
        } catch {
            addSystemEvent("Failed to save settings: \(error.localizedDescription)")
        }
    }

    private func addSystemEvent(_ message: String) {
        // Log to console as a fallback when we can't attach to a task
        print("[AIOpsDesk] \(message)")
    }

    // MARK: - TaskStoreProtocol

    func createTask(input: CreateTaskInput) throws -> AITask {
        let taskID = try idGenerator.nextID(for: input.kind)
        var task = AITask(
            id: taskID,
            kind: input.kind,
            title: input.title,
            status: .inbox,
            goal: input.goal,
            doneCriteria: input.doneCriteria,
            notes: input.notes,
            workingDirectory: input.workingDirectory,
            terminalCommand: input.terminalCommand,
            chromeURL: input.chromeURL
        )
        let createEvent = TaskEvent(
            taskID: taskID,
            level: .info,
            type: .created,
            message: "Task created",
            source: .app,
            isRead: true
        )
        task.events.append(createEvent)
        tasks.append(task)
        saveTasks()
        return task
    }

    func updateTask(_ task: AITask) throws {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else {
            throw TaskStoreError.taskNotFound(task.id)
        }
        var updated = task
        updated.updatedAt = Date()
        tasks[index] = updated
        saveTasks()
    }

    func deleteTask(id: String) throws {
        guard tasks.contains(where: { $0.id == id }) else {
            throw TaskStoreError.taskNotFound(id)
        }
        tasks.removeAll { $0.id == id }
        saveTasks()
    }

    func task(id: String) -> AITask? {
        tasks.first { $0.id == id }
    }

    func addEvent(taskID: String, event: TaskEvent) throws {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else {
            throw TaskStoreError.taskNotFound(taskID)
        }
        tasks[index].events.append(event)
        if !event.isRead {
            tasks[index].unreadEventCount += 1
        }
        tasks[index].updatedAt = Date()
        saveTasks()
    }

    func addInstruction(taskID: String, text: String, channel: InstructionChannel) throws -> TaskInstruction {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else {
            throw TaskStoreError.taskNotFound(taskID)
        }
        let instruction = TaskInstruction(
            taskID: taskID,
            text: text,
            channel: channel
        )
        tasks[index].instructions.append(instruction)
        tasks[index].updatedAt = Date()

        let event = TaskEvent(
            taskID: taskID,
            level: .info,
            type: .instructionSent,
            message: "Instruction added: \(text.prefix(100))",
            source: .user
        )
        tasks[index].events.append(event)
        saveTasks()
        return instruction
    }

    func updateStatus(taskID: String, status: TaskStatus, message: String?) throws {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else {
            throw TaskStoreError.taskNotFound(taskID)
        }
        let oldStatus = tasks[index].status
        tasks[index].status = status
        tasks[index].updatedAt = Date()

        if status == .running, tasks[index].startedAt == nil {
            tasks[index].startedAt = Date()
        }
        if status == .done || status == .failed || status == .cancelled {
            tasks[index].completedAt = Date()
        }

        let eventType: EventType = {
            switch status {
            case .running: return .running
            case .awaitingInput: return .awaitingInput
            case .done: return .completed
            case .failed: return .failed
            case .cancelled: return .cancelled
            default: return .system
            }
        }()

        let msg = message ?? "Status changed from \(oldStatus.displayName) to \(status.displayName)"
        let event = TaskEvent(
            taskID: taskID,
            level: status == .failed ? .error : (status == .done ? .success : .info),
            type: eventType,
            message: msg,
            source: .app
        )
        tasks[index].events.append(event)
        if !event.isRead {
            tasks[index].unreadEventCount += 1
        }
        saveTasks()
    }

    // MARK: - Additional helpers

    func markEventsRead(taskID: String) {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        for i in tasks[index].events.indices {
            tasks[index].events[i].isRead = true
        }
        tasks[index].unreadEventCount = 0
        saveTasks()
    }

    func addDispatchRecord(_ record: DispatchRecord, taskID: String) {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        tasks[index].dispatches.append(record)
        tasks[index].updatedAt = Date()
        saveTasks()
    }

    func updateDispatchRecord(_ record: DispatchRecord, taskID: String) {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        if let di = tasks[index].dispatches.firstIndex(where: { $0.id == record.id }) {
            tasks[index].dispatches[di] = record
            saveTasks()
        }
    }

    func updateInstruction(_ instruction: TaskInstruction) {
        guard let index = tasks.firstIndex(where: { $0.id == instruction.taskID }) else { return }
        if let ii = tasks[index].instructions.firstIndex(where: { $0.id == instruction.id }) {
            tasks[index].instructions[ii] = instruction
            saveTasks()
        }
    }

    func updateSettings(_ newSettings: AppSettings) {
        settings = newSettings
        saveSettings()
    }

    // MARK: - Filtered views

    var sortedTasks: [AITask] {
        tasks.sorted {
            if $0.status.sortOrder != $1.status.sortOrder {
                return $0.status.sortOrder < $1.status.sortOrder
            }
            return $0.updatedAt > $1.updatedAt
        }
    }

    func tasks(for status: TaskStatus) -> [AITask] {
        sortedTasks.filter { $0.status == status }
    }

    func tasks(for kind: TaskKind) -> [AITask] {
        sortedTasks.filter { $0.kind == kind }
    }

    var needsAttentionTasks: [AITask] {
        sortedTasks.filter { $0.status == .awaitingInput || $0.status == .failed }
    }

    var runningTasks: [AITask] {
        sortedTasks.filter { $0.status == .running }
    }

    var recentEvents: [TaskEvent] {
        let allEvents = tasks.flatMap { $0.events }
        return allEvents.sorted { $0.createdAt > $1.createdAt }.prefix(20).map { $0 }
    }
}

// MARK: - Errors

enum TaskStoreError: LocalizedError {
    case taskNotFound(String)

    var errorDescription: String? {
        switch self {
        case .taskNotFound(let id):
            return "Task '\(id)' not found"
        }
    }
}
