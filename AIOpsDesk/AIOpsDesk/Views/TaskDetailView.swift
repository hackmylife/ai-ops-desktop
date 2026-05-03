import SwiftUI

struct TaskDetailView: View {
    let taskID: String
    @EnvironmentObject var store: TaskStore
    @EnvironmentObject var dispatchService: DispatchService

    @State private var showConfirmDispatch = false
    @State private var pendingDispatchTarget: DispatchTarget?
    @State private var errorMessage: String?
    @State private var showError = false
    @State private var showDangerWarning = false
    @State private var dangerPatterns: [String] = []
    @State private var isDispatching = false
    @State private var copyHookResult: String?
    @State private var showCopyHookResult = false

    var task: AITask? {
        store.task(id: taskID)
    }

    var body: some View {
        Group {
            if let task = task {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        // Header
                        taskHeader(task)

                        Divider()

                        // Status & Dispatch buttons
                        actionButtons(task)

                        Divider()

                        // Task metadata
                        taskMetadata(task)

                        Divider()

                        // Event log
                        EventLogView(events: task.events)

                        Divider()

                        // Instruction composer
                        InstructionComposerView(task: task)
                            .environmentObject(store)
                            .environmentObject(dispatchService)
                    }
                    .padding(16)
                }
                .onAppear {
                    store.markEventsRead(taskID: taskID)
                }
            } else {
                emptyDetail
            }
        }
        .frame(minWidth: 380)
        .alert("Dispatch Error", isPresented: $showError) {
            Button("OK") {}
        } message: {
            Text(errorMessage ?? "Unknown error")
        }
        .confirmationDialog(
            "Dispatch Task",
            isPresented: $showConfirmDispatch,
            titleVisibility: .visible
        ) {
            if let target = pendingDispatchTarget, let task = task {
                Button("Dispatch to \(target.displayName)") {
                    executeDispatch(task: task, target: target)
                }
                Button("Cancel", role: .cancel) {}
            }
        } message: {
            if let task = task {
                Text("Dispatch task [\(task.id)] \(task.title) to \(pendingDispatchTarget?.displayName ?? "")?")
            }
        }
        .confirmationDialog(
            "Dangerous Command Detected",
            isPresented: $showDangerWarning,
            titleVisibility: .visible
        ) {
            if let target = pendingDispatchTarget, let task = task {
                Button("Proceed Anyway", role: .destructive) {
                    executeDispatch(task: task, target: target)
                }
                Button("Cancel", role: .cancel) {}
            }
        } message: {
            Text("The command contains potentially dangerous patterns:\n\(dangerPatterns.joined(separator: ", "))\n\nAre you sure you want to proceed?")
        }
    }

    // MARK: - Subviews

    @ViewBuilder
    private func taskHeader(_ task: AITask) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(task.id)
                    .font(.title3.monospaced().bold())
                    .foregroundColor(.accentColor)

                Spacer()

                StatusBadge(status: task.status)
            }

            Text(task.title)
                .font(.title2.bold())
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Label(task.kind.displayName, systemImage: task.kind.systemImage)
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Spacer()

                VStack(alignment: .trailing) {
                    Text("Created \(task.createdAt, style: .relative)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("Updated \(task.updatedAt, style: .relative)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private func actionButtons(_ task: AITask) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Actions")
                .font(.headline)

            // Dispatch buttons
            HStack(spacing: 8) {
                Button {
                    requestDispatch(task: task, target: .terminal)
                } label: {
                    Label("Terminal", systemImage: "terminal")
                }
                .disabled(task.terminalCommand == nil || task.terminalCommand?.isEmpty == true || isDispatching)

                Button {
                    requestDispatch(task: task, target: .chrome)
                } label: {
                    Label("Chrome", systemImage: "globe")
                }
                .disabled(task.chromeURL == nil || task.chromeURL?.isEmpty == true || isDispatching)

                Button {
                    requestDispatch(task: task, target: .terminalAndChrome)
                } label: {
                    Label("Both", systemImage: "rectangle.split.2x1")
                }
                .disabled(isDispatching)
            }
            .buttonStyle(.bordered)

            // Status change buttons
            HStack(spacing: 8) {
                statusButton(task: task, status: .running, label: "Running", systemImage: "play.circle")
                statusButton(task: task, status: .awaitingInput, label: "Awaiting", systemImage: "exclamationmark.circle")
                statusButton(task: task, status: .done, label: "Done", systemImage: "checkmark.circle")
                statusButton(task: task, status: .failed, label: "Failed", systemImage: "xmark.circle")
            }
            .buttonStyle(.bordered)

            // Utility buttons
            HStack(spacing: 8) {
                Button {
                    Task { try? await dispatchService.reopenTarget(for: task) }
                } label: {
                    Label("Reopen", systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(task.dispatches.isEmpty)

                Button {
                    copyTaskPrompt(task)
                } label: {
                    Label("Copy Prompt", systemImage: "doc.on.clipboard")
                }

                Button {
                    copyHookURL(task)
                } label: {
                    Label("Copy Hook URL", systemImage: "link")
                }
            }
            .buttonStyle(.bordered)

            if showCopyHookResult, let result = copyHookResult {
                Text(result)
                    .font(.caption)
                    .foregroundColor(.green)
            }
        }
    }

    @ViewBuilder
    private func statusButton(task: AITask, status: TaskStatus, label: String, systemImage: String) -> some View {
        Button {
            try? store.updateStatus(taskID: task.id, status: status, message: nil)
        } label: {
            Label(label, systemImage: systemImage)
        }
        .disabled(task.status == status)
        .foregroundColor(status.color)
    }

    @ViewBuilder
    private func taskMetadata(_ task: AITask) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Details")
                .font(.headline)

            if let goal = task.goal.nonEmpty {
                MetadataRow(label: "Goal", value: goal)
            }

            if let criteria = task.doneCriteria.nonEmpty {
                MetadataRow(label: "Done Criteria", value: criteria)
            }

            if let notes = task.notes.nonEmpty {
                MetadataRow(label: "Notes", value: notes)
            }

            if let dir = task.workingDirectory {
                MetadataRow(label: "Working Dir", value: dir, isMonospaced: true)
            }

            if let cmd = task.terminalCommand {
                MetadataRow(label: "Command", value: cmd, isMonospaced: true)
            }

            if let url = task.chromeURL {
                MetadataRow(label: "Chrome URL", value: url, isMonospaced: true)
            }

            if let started = task.startedAt {
                MetadataRow(label: "Started", value: started.formatted())
            }

            if let completed = task.completedAt {
                MetadataRow(label: "Completed", value: completed.formatted())
            }
        }
    }

    private var emptyDetail: some View {
        VStack {
            Spacer()
            Image(systemName: "sidebar.right")
                .font(.largeTitle)
                .foregroundColor(.secondary)
            Text("Select a task to view details")
                .foregroundColor(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Actions

    private func requestDispatch(task: AITask, target: DispatchTarget) {
        pendingDispatchTarget = target

        // Check for dangerous commands
        if target == .terminal || target == .terminalAndChrome {
            if let cmd = task.terminalCommand {
                let patterns = ShellEscaper.detectDangerousPatterns(in: cmd)
                if !patterns.isEmpty {
                    dangerPatterns = patterns
                    showDangerWarning = true
                    return
                }
            }
        }

        if store.settings.requireConfirmationBeforeDispatch {
            showConfirmDispatch = true
        } else {
            executeDispatch(task: task, target: target)
        }
    }

    private func executeDispatch(task: AITask, target: DispatchTarget) {
        isDispatching = true
        Task {
            do {
                switch target {
                case .terminal:
                    try await dispatchService.dispatchToTerminal(task: task)
                case .chrome:
                    try await dispatchService.dispatchToChrome(task: task)
                case .terminalAndChrome:
                    try await dispatchService.dispatchBoth(task: task)
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    showError = true
                }
            }
            await MainActor.run {
                isDispatching = false
            }
        }
    }

    private func copyTaskPrompt(_ task: AITask) {
        var parts: [String] = ["Task: [\(task.id)] \(task.title)"]
        if !task.goal.isEmpty { parts.append("Goal: \(task.goal)") }
        if !task.doneCriteria.isEmpty { parts.append("Done Criteria:\n\(task.doneCriteria)") }
        if !task.notes.isEmpty { parts.append("Notes: \(task.notes)") }
        ClipboardService.copy(parts.joined(separator: "\n\n"))
    }

    private func copyHookURL(_ task: AITask) {
        let encoded = task.id.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? task.id
        let url = "aiopsdesk://task-awaiting?id=\(encoded)&message=Awaiting%20input"
        ClipboardService.copy(url)
        copyHookResult = "Hook URL copied to clipboard"
        showCopyHookResult = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            showCopyHookResult = false
        }
    }
}

// MARK: - Helper Views

struct MetadataRow: View {
    let label: String
    let value: String
    var isMonospaced: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            Text(value)
                .font(isMonospaced ? .caption.monospaced() : .body)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
    }
}

extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
}
