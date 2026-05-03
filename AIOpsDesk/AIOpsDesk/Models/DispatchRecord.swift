import Foundation

enum DispatchTarget: String, Codable, CaseIterable, Identifiable {
    case terminal = "terminal"
    case chrome = "chrome"
    case terminalAndChrome = "terminalAndChrome"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .terminal: return "Terminal"
        case .chrome: return "Chrome"
        case .terminalAndChrome: return "Terminal + Chrome"
        }
    }

    var systemImage: String {
        switch self {
        case .terminal: return "terminal"
        case .chrome: return "globe"
        case .terminalAndChrome: return "rectangle.split.2x1"
        }
    }
}

enum DispatchResult: String, Codable {
    case pending = "pending"
    case launched = "launched"
    case failed = "failed"
}

struct DispatchRecord: Identifiable, Codable, Equatable {
    var id: UUID
    var taskID: String
    var target: DispatchTarget
    var createdAt: Date
    var commandOrURL: String
    var result: DispatchResult
    var windowHint: String?

    init(
        id: UUID = UUID(),
        taskID: String,
        target: DispatchTarget,
        createdAt: Date = Date(),
        commandOrURL: String,
        result: DispatchResult = .pending,
        windowHint: String? = nil
    ) {
        self.id = id
        self.taskID = taskID
        self.target = target
        self.createdAt = createdAt
        self.commandOrURL = commandOrURL
        self.result = result
        self.windowHint = windowHint
    }
}
