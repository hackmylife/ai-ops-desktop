import Foundation

protocol DispatchServiceProtocol {
    func dispatchToTerminal(task: AITask) async throws
    func dispatchToChrome(task: AITask) async throws
    func dispatchBoth(task: AITask) async throws
    func sendInstruction(_ instruction: TaskInstruction, to task: AITask) async throws
    func reopenTarget(for task: AITask) async throws
}

@MainActor
class DispatchService: ObservableObject, DispatchServiceProtocol {
    private let terminalService = TerminalDispatchService()
    private let chromeService = ChromeDispatchService()
    private let store: TaskStore

    init(store: TaskStore) {
        self.store = store
    }

    // MARK: - DispatchServiceProtocol

    func dispatchToTerminal(task: AITask) async throws {
        var record = DispatchRecord(
            taskID: task.id,
            target: .terminal,
            commandOrURL: task.terminalCommand ?? ""
        )

        do {
            try await terminalService.dispatch(task: task)
            record.result = .launched
            record.windowHint = "[\(task.id)]"

            store.addDispatchRecord(record, taskID: task.id)

            let event = TaskEvent(
                taskID: task.id,
                level: .info,
                type: .dispatched,
                message: "Dispatched to Terminal",
                source: .app
            )
            try store.addEvent(taskID: task.id, event: event)
            try store.updateStatus(taskID: task.id, status: .running, message: "Terminal dispatch started")

        } catch {
            record.result = .failed
            store.addDispatchRecord(record, taskID: task.id)

            let event = TaskEvent(
                taskID: task.id,
                level: .error,
                type: .system,
                message: "Terminal dispatch failed: \(error.localizedDescription)",
                source: .app
            )
            try? store.addEvent(taskID: task.id, event: event)
            throw error
        }
    }

    func dispatchToChrome(task: AITask) async throws {
        guard let url = task.chromeURL, !url.isEmpty else {
            let event = TaskEvent(
                taskID: task.id,
                level: .error,
                type: .system,
                message: "Chrome dispatch failed: no URL specified",
                source: .app
            )
            try? store.addEvent(taskID: task.id, event: event)
            throw DispatchError.noURLSpecified
        }

        var record = DispatchRecord(
            taskID: task.id,
            target: .chrome,
            commandOrURL: url
        )

        do {
            let settings = store.settings
            try await chromeService.dispatch(url: url, browserApp: settings.browserApp)
            record.result = .launched

            store.addDispatchRecord(record, taskID: task.id)

            let event = TaskEvent(
                taskID: task.id,
                level: .info,
                type: .dispatched,
                message: "Dispatched to Chrome: \(url)",
                source: .app
            )
            try store.addEvent(taskID: task.id, event: event)

        } catch {
            record.result = .failed
            store.addDispatchRecord(record, taskID: task.id)

            let event = TaskEvent(
                taskID: task.id,
                level: .error,
                type: .system,
                message: "Chrome dispatch failed: \(error.localizedDescription)",
                source: .app
            )
            try? store.addEvent(taskID: task.id, event: event)
            throw error
        }
    }

    func dispatchBoth(task: AITask) async throws {
        var terminalError: Error?
        var chromeError: Error?

        do {
            try await dispatchToTerminal(task: task)
        } catch {
            terminalError = error
        }

        do {
            try await dispatchToChrome(task: task)
        } catch {
            chromeError = error
        }

        if let e = terminalError ?? chromeError {
            throw e
        }
    }

    func sendInstruction(_ instruction: TaskInstruction, to task: AITask) async throws {
        switch instruction.channel {
        case .terminal:
            do {
                try await terminalService.sendInstruction(instruction.text, taskID: task.id)
                var updated = instruction
                updated.status = .sent
                updated.sentAt = Date()
                store.updateInstruction(updated)

                let event = TaskEvent(
                    taskID: task.id,
                    level: .info,
                    type: .instructionSent,
                    message: "Instruction sent to Terminal",
                    source: .user
                )
                try? store.addEvent(taskID: task.id, event: event)

            } catch {
                // Fallback: copy to clipboard and bring Terminal to front
                ClipboardService.copy(instruction.text)
                try? await terminalService.bringTerminalToFront(taskID: task.id)

                var updated = instruction
                updated.status = .copied
                store.updateInstruction(updated)

                let event = TaskEvent(
                    taskID: task.id,
                    level: .warning,
                    type: .instructionSent,
                    message: "Could not send directly. Instruction copied to clipboard. Error: \(error.localizedDescription)",
                    source: .user
                )
                try? store.addEvent(taskID: task.id, event: event)
            }

        case .chromeClipboard:
            ClipboardService.copy(instruction.text)
            let settings = store.settings
            try? await chromeService.bringToFront(browserApp: settings.browserApp)

            var updated = instruction
            updated.status = .copied
            store.updateInstruction(updated)

            let event = TaskEvent(
                taskID: task.id,
                level: .info,
                type: .instructionSent,
                message: "Instruction copied to clipboard. Paste into Chrome.",
                source: .user
            )
            try? store.addEvent(taskID: task.id, event: event)

        case .clipboardOnly:
            ClipboardService.copy(instruction.text)
            var updated = instruction
            updated.status = .copied
            store.updateInstruction(updated)

            let event = TaskEvent(
                taskID: task.id,
                level: .info,
                type: .instructionSent,
                message: "Instruction copied to clipboard",
                source: .user
            )
            try? store.addEvent(taskID: task.id, event: event)

        case .internalNote:
            var updated = instruction
            updated.status = .sent
            store.updateInstruction(updated)

            let event = TaskEvent(
                taskID: task.id,
                level: .info,
                type: .instructionSent,
                message: "Internal note saved",
                source: .user
            )
            try? store.addEvent(taskID: task.id, event: event)
        }
    }

    func reopenTarget(for task: AITask) async throws {
        // Find last dispatch record and try to re-open it
        if let last = task.dispatches.last {
            switch last.target {
            case .terminal:
                try await terminalService.bringTerminalToFront(taskID: task.id)
            case .chrome:
                if let url = task.chromeURL {
                    let settings = store.settings
                    try await chromeService.dispatch(url: url, browserApp: settings.browserApp)
                }
            case .terminalAndChrome:
                try? await terminalService.bringTerminalToFront(taskID: task.id)
                if let url = task.chromeURL {
                    let settings = store.settings
                    try? await chromeService.dispatch(url: url, browserApp: settings.browserApp)
                }
            }
        }
    }
}
