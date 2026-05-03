import Foundation

enum EventLevel: String, Codable {
    case debug = "debug"
    case info = "info"
    case warning = "warning"
    case error = "error"
    case success = "success"

    var systemImage: String {
        switch self {
        case .debug: return "ant"
        case .info: return "info.circle"
        case .warning: return "exclamationmark.triangle"
        case .error: return "xmark.octagon"
        case .success: return "checkmark.circle"
        }
    }
}

enum EventType: String, Codable {
    case created = "created"
    case dispatched = "dispatched"
    case running = "running"
    case awaitingInput = "awaitingInput"
    case instructionSent = "instructionSent"
    case completed = "completed"
    case failed = "failed"
    case cancelled = "cancelled"
    case externalCallback = "externalCallback"
    case system = "system"
}

enum EventSource: String, Codable {
    case app = "app"
    case terminal = "terminal"
    case chrome = "chrome"
    case urlScheme = "urlScheme"
    case notificationAction = "notificationAction"
    case user = "user"

    var displayName: String {
        switch self {
        case .app: return "App"
        case .terminal: return "Terminal"
        case .chrome: return "Chrome"
        case .urlScheme: return "URL Scheme"
        case .notificationAction: return "Notification"
        case .user: return "User"
        }
    }
}

struct TaskEvent: Identifiable, Codable, Equatable {
    var id: UUID
    var taskID: String
    var level: EventLevel
    var type: EventType
    var message: String
    var createdAt: Date
    var source: EventSource
    var isRead: Bool

    init(
        id: UUID = UUID(),
        taskID: String,
        level: EventLevel,
        type: EventType,
        message: String,
        createdAt: Date = Date(),
        source: EventSource,
        isRead: Bool = false
    ) {
        self.id = id
        self.taskID = taskID
        self.level = level
        self.type = type
        self.message = message
        self.createdAt = createdAt
        self.source = source
        self.isRead = isRead
    }
}
