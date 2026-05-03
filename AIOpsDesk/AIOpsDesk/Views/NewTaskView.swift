import SwiftUI

struct NewTaskView: View {
    @EnvironmentObject var store: TaskStore
    @Environment(\.dismiss) var dismiss

    @State private var kind: TaskKind = .aiCoding
    @State private var title: String = ""
    @State private var goal: String = ""
    @State private var doneCriteria: String = ""
    @State private var notes: String = ""
    @State private var workingDirectory: String = ""
    @State private var terminalCommand: String = ""
    @State private var chromeURL: String = ""
    @State private var errorMessage: String?
    @State private var createdTask: AITask?

    var onTaskCreated: ((AITask) -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("New Task")
                    .font(.headline)
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.escape)
                Button("Create") { createTask() }
                    .keyboardShortcut(.return, modifiers: .command)
                    .buttonStyle(.borderedProminent)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(16)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Kind picker
                    FormSection("Kind") {
                        Picker("Kind", selection: $kind) {
                            ForEach(TaskKind.allCases) { k in
                                HStack {
                                    Image(systemName: k.systemImage)
                                    Text(k.displayName)
                                }.tag(k)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }

                    // Title
                    FormSection("Title *") {
                        TextField("Enter task title", text: $title)
                            .textFieldStyle(.roundedBorder)
                    }

                    // Kind-specific fields
                    if kind == .aiCoding || kind == .manualWork {
                        FormSection("Working Directory") {
                            HStack {
                                TextField("/path/to/repo", text: $workingDirectory)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(.body, design: .monospaced))

                                Button("Browse") {
                                    browseDirectory()
                                }
                                .buttonStyle(.bordered)
                            }
                        }

                        FormSection("Terminal Command") {
                            ZStack(alignment: .topLeading) {
                                if terminalCommand.isEmpty {
                                    Text("e.g. claude \"Fix the login bug\"")
                                        .foregroundColor(.secondary)
                                        .font(.system(.body, design: .monospaced))
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 8)
                                }
                                TextEditor(text: $terminalCommand)
                                    .font(.system(.body, design: .monospaced))
                                    .frame(minHeight: 80)
                            }
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                            )

                            if !terminalCommand.isEmpty && ShellEscaper.isDangerous(terminalCommand) {
                                HStack {
                                    Image(systemName: "exclamationmark.triangle")
                                        .foregroundColor(.orange)
                                    Text("Contains potentially dangerous patterns")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                }
                            }
                        }
                    }

                    if kind == .research || kind == .report || kind == .other {
                        FormSection("Chrome URL") {
                            TextField("https://chatgpt.com/", text: $chromeURL)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                    }

                    // Goal
                    FormSection("Goal") {
                        ZStack(alignment: .topLeading) {
                            if goal.isEmpty {
                                Text("What do you want to achieve?")
                                    .foregroundColor(.secondary)
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 8)
                            }
                            TextEditor(text: $goal)
                                .frame(minHeight: 60)
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                        )
                    }

                    // Done Criteria
                    FormSection("Done Criteria") {
                        ZStack(alignment: .topLeading) {
                            if doneCriteria.isEmpty {
                                Text("How will you know it's done?")
                                    .foregroundColor(.secondary)
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 8)
                            }
                            TextEditor(text: $doneCriteria)
                                .frame(minHeight: 60)
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                        )
                    }

                    // Notes
                    FormSection("Notes") {
                        ZStack(alignment: .topLeading) {
                            if notes.isEmpty {
                                Text("Any additional notes or context")
                                    .foregroundColor(.secondary)
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 8)
                            }
                            TextEditor(text: $notes)
                                .frame(minHeight: 60)
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                        )
                    }

                    if let error = errorMessage {
                        Text(error)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }
                .padding(16)
            }
        }
        .frame(width: 560, height: 600)
    }

    private func createTask() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        let input = CreateTaskInput(
            kind: kind,
            title: trimmedTitle,
            goal: goal,
            doneCriteria: doneCriteria,
            notes: notes,
            workingDirectory: workingDirectory.nonEmpty,
            terminalCommand: terminalCommand.nonEmpty,
            chromeURL: chromeURL.nonEmpty
        )

        do {
            let task = try store.createTask(input: input)
            onTaskCreated?(task)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func browseDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Select"
        if panel.runModal() == .OK {
            workingDirectory = panel.url?.path ?? workingDirectory
        }
    }
}

struct FormSection<Content: View>: View {
    let label: String
    let content: Content

    init(_ label: String, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.subheadline.bold())
                .foregroundColor(.secondary)
            content
        }
    }
}
