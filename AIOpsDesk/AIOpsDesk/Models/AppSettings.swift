import Foundation

enum TerminalApp: String, Codable, CaseIterable, Identifiable {
    case terminal = "terminal"
    case iterm2 = "iterm2"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .terminal: return "Terminal"
        case .iterm2: return "iTerm2"
        }
    }

    var bundleIdentifier: String {
        switch self {
        case .terminal: return "com.apple.Terminal"
        case .iterm2: return "com.googlecode.iterm2"
        }
    }
}

enum BrowserApp: String, Codable, CaseIterable, Identifiable {
    case chrome = "chrome"
    case safari = "safari"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .chrome: return "Google Chrome"
        case .safari: return "Safari"
        }
    }

    var bundleIdentifier: String {
        switch self {
        case .chrome: return "com.google.Chrome"
        case .safari: return "com.apple.Safari"
        }
    }
}

struct AppSettings: Codable, Equatable {
    var idDigits: Int
    var enableLocalNotifications: Bool
    var enableURLSchemeCallbacks: Bool
    var terminalApp: TerminalApp
    var browserApp: BrowserApp
    var requireConfirmationBeforeDispatch: Bool
    var copyInstructionToClipboardByDefault: Bool
    var staleRunningTaskMinutes: Int
    var enableChromePaste: Bool
    var enableClipboardFallback: Bool

    static let `default` = AppSettings(
        idDigits: 2,
        enableLocalNotifications: true,
        enableURLSchemeCallbacks: true,
        terminalApp: .terminal,
        browserApp: .chrome,
        requireConfirmationBeforeDispatch: true,
        copyInstructionToClipboardByDefault: true,
        staleRunningTaskMinutes: 30,
        enableChromePaste: false,
        enableClipboardFallback: true
    )
}
