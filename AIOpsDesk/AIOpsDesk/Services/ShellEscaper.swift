import Foundation

enum ShellEscaper {
    /// Wraps a string in single quotes, escaping any single quotes within
    static func singleQuote(_ string: String) -> String {
        let escaped = string.replacingOccurrences(of: "'", with: "'\\''")
        return "'\(escaped)'"
    }

    /// Escapes a string for use in double quotes
    static func doubleQuote(_ string: String) -> String {
        var escaped = string
        escaped = escaped.replacingOccurrences(of: "\\", with: "\\\\")
        escaped = escaped.replacingOccurrences(of: "\"", with: "\\\"")
        escaped = escaped.replacingOccurrences(of: "$", with: "\\$")
        escaped = escaped.replacingOccurrences(of: "`", with: "\\`")
        return "\"\(escaped)\""
    }

    /// Escapes a string for use in AppleScript (double-quoted context)
    static func appleScript(_ string: String) -> String {
        var escaped = string
        escaped = escaped.replacingOccurrences(of: "\\", with: "\\\\")
        escaped = escaped.replacingOccurrences(of: "\"", with: "\\\"")
        return escaped
    }

    // MARK: - Dangerous command detection

    static let dangerousPatterns: [String] = [
        "rm -rf",
        "sudo",
        "chmod -R",
        "chown -R",
        "curl | sh",
        "curl|sh",
        "wget | sh",
        "wget|sh",
        "git push --force",
        "git push -f",
        "drop database",
        "DROP DATABASE",
        "DELETE FROM",
        "TRUNCATE",
    ]

    static func detectDangerousPatterns(in command: String) -> [String] {
        dangerousPatterns.filter { pattern in
            command.range(of: pattern, options: .caseInsensitive) != nil
        }
    }

    static func isDangerous(_ command: String) -> Bool {
        !detectDangerousPatterns(in: command).isEmpty
    }
}
