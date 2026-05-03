import SwiftUI

struct InstructionComposerView: View {
    let task: AITask
    @EnvironmentObject var store: TaskStore
    @EnvironmentObject var dispatchService: DispatchService

    @State private var instructionText: String = ""
    @State private var selectedChannel: InstructionChannel = .terminal
    @State private var isSending = false
    @State private var sendResult: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Send Instruction")
                .font(.headline)

            // Channel selector
            Picker("Channel", selection: $selectedChannel) {
                ForEach(InstructionChannel.allCases, id: \.self) { channel in
                    Text(channel.displayName).tag(channel)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            // Text editor
            ZStack(alignment: .topLeading) {
                if instructionText.isEmpty {
                    Text("Enter instruction for the AI task...")
                        .foregroundColor(.secondary)
                        .font(.body)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 8)
                }
                TextEditor(text: $instructionText)
                    .font(.body)
                    .frame(minHeight: 80, maxHeight: 120)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
            )

            // Result message
            if let result = sendResult {
                Text(result)
                    .font(.caption)
                    .foregroundColor(result.contains("Failed") ? .red : .green)
            }

            HStack {
                Spacer()
                Button("Send") {
                    sendInstruction()
                }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(instructionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending)
                .buttonStyle(.borderedProminent)
            }

            // Instruction history
            if !task.instructions.isEmpty {
                Divider()
                Text("Instruction History")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(task.instructions.sorted { $0.createdAt > $1.createdAt }) { instruction in
                            InstructionHistoryRow(instruction: instruction)
                        }
                    }
                }
                .frame(maxHeight: 150)
            }
        }
    }

    private func sendInstruction() {
        let text = instructionText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        isSending = true
        sendResult = nil

        Task {
            do {
                let instruction = try store.addInstruction(taskID: task.id, text: text, channel: selectedChannel)
                if let refreshedTask = store.task(id: task.id) {
                    try await dispatchService.sendInstruction(instruction, to: refreshedTask)
                }
                await MainActor.run {
                    sendResult = "Instruction sent successfully"
                    instructionText = ""
                    isSending = false
                }
            } catch {
                await MainActor.run {
                    sendResult = "Failed: \(error.localizedDescription)"
                    isSending = false
                }
            }
        }
    }
}

struct InstructionHistoryRow: View {
    let instruction: TaskInstruction

    var statusColor: Color {
        switch instruction.status {
        case .draft: return .secondary
        case .copied: return .blue
        case .sent: return .green
        case .failed: return .red
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(instruction.channel.displayName)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                Text(instruction.status.displayName)
                    .font(.caption2)
                    .foregroundColor(statusColor)
                Text(instruction.createdAt, style: .relative)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            Text(instruction.text)
                .font(.caption)
                .lineLimit(3)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(Color.secondary.opacity(0.05))
        .cornerRadius(4)
    }
}

extension InstructionChannel: CaseIterable {
    public static var allCases: [InstructionChannel] {
        [.terminal, .chromeClipboard, .clipboardOnly, .internalNote]
    }
}
