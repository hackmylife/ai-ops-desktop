import Foundation

enum InstructionChannel: String, Codable {
    case terminal = "terminal"
    case chromeClipboard = "chromeClipboard"
    case clipboardOnly = "clipboardOnly"
    case internalNote = "internalNote"

    var displayName: String {
        switch self {
        case .terminal: return "Terminal"
        case .chromeClipboard: return "Chrome (Clipboard)"
        case .clipboardOnly: return "Clipboard Only"
        case .internalNote: return "Internal Note"
        }
    }
}

enum InstructionStatus: String, Codable {
    case draft = "draft"
    case copied = "copied"
    case sent = "sent"
    case failed = "failed"

    var displayName: String {
        switch self {
        case .draft: return "Draft"
        case .copied: return "Copied"
        case .sent: return "Sent"
        case .failed: return "Failed"
        }
    }
}

struct TaskInstruction: Identifiable, Codable, Equatable {
    var id: UUID
    var taskID: String
    var text: String
    var createdAt: Date
    var sentAt: Date?
    var channel: InstructionChannel
    var status: InstructionStatus

    init(
        id: UUID = UUID(),
        taskID: String,
        text: String,
        createdAt: Date = Date(),
        sentAt: Date? = nil,
        channel: InstructionChannel,
        status: InstructionStatus = .draft
    ) {
        self.id = id
        self.taskID = taskID
        self.text = text
        self.createdAt = createdAt
        self.sentAt = sentAt
        self.channel = channel
        self.status = status
    }
}
