import Foundation
import AppKit

class TerminalDispatchService {

    // MARK: - Dispatch to Terminal

    func dispatch(task: AITask) async throws {
        let script = buildWrapperScript(task: task)
        try await openTerminalWithScript(script, taskID: task.id, title: task.title)
    }

    // MARK: - Script generation

    func buildWrapperScript(task: AITask) -> String {
        let taskID = task.id
        let titleEscaped = ShellEscaper.appleScript(task.title)
        let workDir = task.workingDirectory ?? "~"
        let command = task.terminalCommand ?? "echo 'No command specified'"

        let escapedWorkDir = ShellEscaper.singleQuote(workDir)

        // Encode the user command so we can embed it safely in a here-doc
        let userCommand = command

        let script = """
        cd \(escapedWorkDir) 2>/dev/null || cd ~
        printf '\\033]0;[\(taskID)] \(titleEscaped)\\007'
        open "aiopsdesk://task-log?id=\(taskID.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? taskID)&level=info&message=Started"
        set -o pipefail
        {
        \(userCommand)
        } 2>&1 | tee "/tmp/aiopsdesk-\(taskID).log"
        _aiopsdesk_status=${PIPESTATUS[0]:-$?}
        if [ "$_aiopsdesk_status" -eq 0 ]; then
          open "aiopsdesk://task-done?id=\(taskID.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? taskID)&exitCode=0&message=Completed"
        else
          open "aiopsdesk://task-failed?id=\(taskID.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? taskID)&exitCode=$_aiopsdesk_status&message=Failed+with+exit+code+$_aiopsdesk_status"
        fi
        """
        return script
    }

    // MARK: - AppleScript execution

    func openTerminalWithScript(_ script: String, taskID: String, title: String) async throws {
        // Escape the script for embedding in AppleScript string
        let escapedScript = ShellEscaper.appleScript(script)

        let appleScript = """
        tell application "Terminal"
            activate
            do script "\(escapedScript)"
        end tell
        """

        try await runAppleScript(appleScript)
    }

    // MARK: - Send instruction to Terminal

    func sendInstruction(_ text: String, taskID: String) async throws {
        // Try to find a Terminal window/tab with [taskID] in the title
        let escapedText = ShellEscaper.appleScript(text)
        let escapedTaskID = ShellEscaper.appleScript("[\(taskID)]")

        let appleScript = """
        tell application "Terminal"
            set targetTab to missing value
            repeat with w in windows
                repeat with t in tabs of w
                    if custom title of t contains "\(escapedTaskID)" or name of t contains "\(escapedTaskID)" then
                        set targetTab to t
                        exit repeat
                    end if
                end repeat
                if targetTab is not missing value then exit repeat
            end repeat
            if targetTab is not missing value then
                do script "\(escapedText)" in targetTab
                return "sent"
            else
                return "not_found"
            end if
        end tell
        """

        let result = try await runAppleScriptWithResult(appleScript)
        if result?.trimmingCharacters(in: .whitespacesAndNewlines) != "sent" {
            throw DispatchError.terminalTabNotFound(taskID)
        }
    }

    func bringTerminalToFront(taskID: String) async throws {
        let escapedTaskID = ShellEscaper.appleScript("[\(taskID)]")

        let appleScript = """
        tell application "Terminal"
            activate
            repeat with w in windows
                repeat with t in tabs of w
                    if custom title of t contains "\(escapedTaskID)" or name of t contains "\(escapedTaskID)" then
                        set current settings of t to current settings of t
                        set index of w to 1
                        return
                    end if
                end repeat
            end repeat
        end tell
        """

        try await runAppleScript(appleScript)
    }

    // MARK: - AppleScript helpers

    private func runAppleScript(_ script: String) async throws {
        _ = try await runAppleScriptWithResult(script)
    }

    private func runAppleScriptWithResult(_ script: String) async throws -> String? {
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var error: NSDictionary?
                let appleScript = NSAppleScript(source: script)
                let result = appleScript?.executeAndReturnError(&error)
                if let error = error {
                    let msg = error["NSAppleScriptErrorMessage"] as? String ?? "AppleScript error"
                    continuation.resume(throwing: DispatchError.appleScriptFailed(msg))
                } else {
                    continuation.resume(returning: result?.stringValue)
                }
            }
        }
    }
}

// MARK: - Errors

enum DispatchError: LocalizedError {
    case appleScriptFailed(String)
    case terminalTabNotFound(String)
    case noURLSpecified
    case taskNotFound(String)

    var errorDescription: String? {
        switch self {
        case .appleScriptFailed(let msg): return "AppleScript failed: \(msg)"
        case .terminalTabNotFound(let id): return "No Terminal tab found for task \(id)"
        case .noURLSpecified: return "No Chrome URL specified for this task"
        case .taskNotFound(let id): return "Task \(id) not found"
        }
    }
}
