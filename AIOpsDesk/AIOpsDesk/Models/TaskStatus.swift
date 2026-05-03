import Foundation
import SwiftUI

enum TaskStatus: String, Codable, CaseIterable, Identifiable {
    case inbox = "inbox"
    case running = "running"
    case awaitingInput = "awaitingInput"
    case paused = "paused"
    case done = "done"
    case failed = "failed"
    case cancelled = "cancelled"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .inbox: return "Inbox"
        case .running: return "Running"
        case .awaitingInput: return "Awaiting Input"
        case .paused: return "Paused"
        case .done: return "Done"
        case .failed: return "Failed"
        case .cancelled: return "Cancelled"
        }
    }

    var systemImage: String {
        switch self {
        case .inbox: return "tray"
        case .running: return "play.circle"
        case .awaitingInput: return "exclamationmark.circle"
        case .paused: return "pause.circle"
        case .done: return "checkmark.circle"
        case .failed: return "xmark.circle"
        case .cancelled: return "slash.circle"
        }
    }

    var color: Color {
        switch self {
        case .inbox: return .secondary
        case .running: return .blue
        case .awaitingInput: return .orange
        case .paused: return .yellow
        case .done: return .green
        case .failed: return .red
        case .cancelled: return .gray
        }
    }

    /// Sort priority (lower = higher priority in list)
    var sortOrder: Int {
        switch self {
        case .awaitingInput: return 0
        case .failed: return 1
        case .running: return 2
        case .inbox: return 3
        case .done: return 4
        case .cancelled: return 5
        case .paused: return 6
        }
    }
}
