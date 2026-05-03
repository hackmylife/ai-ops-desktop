import Foundation

struct AITask: Identifiable, Codable, Equatable {
    var id: String              // "C-01"
    var kind: TaskKind
    var title: String
    var status: TaskStatus
    var goal: String
    var doneCriteria: String
    var notes: String

    var workingDirectory: String?
    var terminalCommand: String?
    var chromeURL: String?

    var createdAt: Date
    var updatedAt: Date
    var startedAt: Date?
    var completedAt: Date?

    var events: [TaskEvent]
    var instructions: [TaskInstruction]
    var dispatches: [DispatchRecord]

    var unreadEventCount: Int
    var lastKnownWindowHint: String?

    init(
        id: String,
        kind: TaskKind,
        title: String,
        status: TaskStatus = .inbox,
        goal: String = "",
        doneCriteria: String = "",
        notes: String = "",
        workingDirectory: String? = nil,
        terminalCommand: String? = nil,
        chromeURL: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        startedAt: Date? = nil,
        completedAt: Date? = nil,
        events: [TaskEvent] = [],
        instructions: [TaskInstruction] = [],
        dispatches: [DispatchRecord] = [],
        unreadEventCount: Int = 0,
        lastKnownWindowHint: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.status = status
        self.goal = goal
        self.doneCriteria = doneCriteria
        self.notes = notes
        self.workingDirectory = workingDirectory
        self.terminalCommand = terminalCommand
        self.chromeURL = chromeURL
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.events = events
        self.instructions = instructions
        self.dispatches = dispatches
        self.unreadEventCount = unreadEventCount
        self.lastKnownWindowHint = lastKnownWindowHint
    }
}

struct CreateTaskInput {
    var kind: TaskKind
    var title: String
    var goal: String
    var doneCriteria: String
    var notes: String
    var workingDirectory: String?
    var terminalCommand: String?
    var chromeURL: String?
}
