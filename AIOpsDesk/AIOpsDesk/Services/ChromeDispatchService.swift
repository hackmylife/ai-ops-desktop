import Foundation
import AppKit

class ChromeDispatchService {

    // MARK: - Open URL in Chrome

    func dispatch(url: String, browserApp: BrowserApp = .chrome) async throws {
        guard !url.isEmpty, let _ = URL(string: url) else {
            throw DispatchError.noURLSpecified
        }

        let escapedURL = ShellEscaper.appleScript(url)
        let appName = browserApp == .chrome ? "Google Chrome" : "Safari"

        let appleScript = """
        tell application "\(appName)"
            activate
            open location "\(escapedURL)"
        end tell
        """

        try await runAppleScript(appleScript)
    }

    // MARK: - Bring Chrome to front

    func bringToFront(browserApp: BrowserApp = .chrome) async throws {
        let appName = browserApp == .chrome ? "Google Chrome" : "Safari"
        let script = """
        tell application "\(appName)"
            activate
        end tell
        """
        try await runAppleScript(script)
    }

    // MARK: - AppleScript helpers

    private func runAppleScript(_ script: String) async throws {
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var error: NSDictionary?
                let appleScript = NSAppleScript(source: script)
                appleScript?.executeAndReturnError(&error)
                if let error = error {
                    let msg = error["NSAppleScriptErrorMessage"] as? String ?? "AppleScript error"
                    continuation.resume(throwing: DispatchError.appleScriptFailed(msg))
                } else {
                    continuation.resume(returning: ())
                }
            }
        }
    }
}
