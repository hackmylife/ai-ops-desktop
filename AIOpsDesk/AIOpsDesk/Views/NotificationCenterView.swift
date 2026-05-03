import SwiftUI

struct NotificationCenterView: View {
    @EnvironmentObject var store: TaskStore
    @EnvironmentObject var dispatchService: DispatchService
    @Binding var selectedTaskID: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Needs Attention
                if !store.needsAttentionTasks.isEmpty {
                    sectionHeader("Needs Attention", systemImage: "exclamationmark.triangle.fill", color: .orange)
                    ForEach(store.needsAttentionTasks) { task in
                        NotificationCard(
                            task: task,
                            selectedTaskID: $selectedTaskID
                        )
                        .environmentObject(store)
                        .environmentObject(dispatchService)
                    }
                }

                // Running Now
                if !store.runningTasks.isEmpty {
                    sectionHeader("Running Now", systemImage: "play.circle.fill", color: .blue)
                    ForEach(store.runningTasks) { task in
                        NotificationCard(
                            task: task,
                            selectedTaskID: $selectedTaskID
                        )
                        .environmentObject(store)
                        .environmentObject(dispatchService)
                    }
                }

                // Recent Events
                let recentEvents = store.recentEvents
                if !recentEvents.isEmpty {
                    sectionHeader("Recent Events", systemImage: "clock.fill", color: .secondary)
                    ForEach(recentEvents) { event in
                        RecentEventCard(event: event, selectedTaskID: $selectedTaskID)
                    }
                }

                // Completed Recently
                let completedRecently = store.tasks(for: .done)
                    .filter { $0.completedAt != nil }
                    .sorted { ($0.completedAt ?? Date.distantPast) > ($1.completedAt ?? Date.distantPast) }
                    .prefix(5)

                if !completedRecently.isEmpty {
                    sectionHeader("Completed Recently", systemImage: "checkmark.circle.fill", color: .green)
                    ForEach(completedRecently) { task in
                        NotificationCard(
                            task: task,
                            selectedTaskID: $selectedTaskID,
                            compact: true
                        )
                        .environmentObject(store)
                        .environmentObject(dispatchService)
                    }
                }

                if store.needsAttentionTasks.isEmpty &&
                    store.runningTasks.isEmpty &&
                    store.recentEvents.isEmpty {
                    emptyState
                }
            }
            .padding(12)
        }
    }

    private func sectionHeader(_ title: String, systemImage: String, color: Color) -> some View {
        HStack {
            Image(systemName: systemImage)
                .foregroundColor(color)
            Text(title)
                .font(.subheadline.bold())
                .foregroundColor(color)
        }
        .padding(.top, 4)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: "bell.slash")
                .font(.largeTitle)
                .foregroundColor(.secondary)
            Text("Nothing needs attention")
                .foregroundColor(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }
}

struct NotificationCard: View {
    let task: AITask
    @Binding var selectedTaskID: String?
    var compact: Bool = false

    @EnvironmentObject var store: TaskStore
    @EnvironmentObject var dispatchService: DispatchService

    @State private var showInstructionComposer = false
    @State private var quickInstruction = ""

    var lastEvent: TaskEvent? {
        task.events.sorted { $0.createdAt > $1.createdAt }.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(task.id)
                    .font(.caption.monospaced().bold())
                    .foregroundColor(.accentColor)

                StatusBadge(status: task.status)

                Spacer()

                Text(task.updatedAt, style: .relative)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Text(task.title)
                .font(.body)
                .lineLimit(compact ? 1 : 2)

            if let event = lastEvent, !compact {
                HStack(spacing: 4) {
                    Image(systemName: event.level.systemImage)
                        .font(.caption2)
                    Text(event.message)
                        .font(.caption)
                        .lineLimit(2)
                }
                .foregroundColor(.secondary)
            }

            if !compact {
                // Quick instruction input for awaiting tasks
                if task.status == .awaitingInput {
                    HStack {
                        TextField("Quick instruction...", text: $quickInstruction)
                            .textFieldStyle(.roundedBorder)
                            .font(.caption)

                        Button("Send") {
                            sendQuickInstruction()
                        }
                        .buttonStyle(.bordered)
                        .font(.caption)
                        .disabled(quickInstruction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                HStack(spacing: 6) {
                    Button("Open") {
                        selectedTaskID = task.id
                    }
                    .buttonStyle(.bordered)
                    .font(.caption)

                    Button("Done") {
                        try? store.updateStatus(taskID: task.id, status: .done, message: nil)
                    }
                    .buttonStyle(.bordered)
                    .font(.caption)
                    .disabled(task.status == .done)

                    Button("Failed") {
                        try? store.updateStatus(taskID: task.id, status: .failed, message: nil)
                    }
                    .buttonStyle(.bordered)
                    .font(.caption)
                    .disabled(task.status == .failed)
                    .foregroundColor(.red)
                }
            }
        }
        .padding(10)
        .background(cardBackground)
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(task.status.color.opacity(0.3), lineWidth: 1)
        )
    }

    private var cardBackground: Color {
        switch task.status {
        case .awaitingInput: return Color.orange.opacity(0.05)
        case .failed: return Color.red.opacity(0.05)
        case .running: return Color.blue.opacity(0.05)
        default: return Color(NSColor.controlBackgroundColor)
        }
    }

    private func sendQuickInstruction() {
        let text = quickInstruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        Task {
            do {
                let instruction = try store.addInstruction(taskID: task.id, text: text, channel: .terminal)
                try await dispatchService.sendInstruction(instruction, to: task)
                await MainActor.run { quickInstruction = "" }
            } catch {
                print("[NotificationCenterView] Failed to send instruction: \(error)")
            }
        }
    }
}

struct RecentEventCard: View {
    let event: TaskEvent
    @Binding var selectedTaskID: String?

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: event.level.systemImage)
                .font(.caption)
                .foregroundColor(levelColor)
                .frame(width: 14)

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(event.taskID)
                        .font(.caption.monospaced().bold())
                        .foregroundColor(.accentColor)
                    Text(event.message)
                        .font(.caption)
                        .lineLimit(2)
                    Spacer()
                }
                Text(event.createdAt, style: .relative)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Button("Open") {
                selectedTaskID = event.taskID
            }
            .buttonStyle(.bordered)
            .font(.caption2)
        }
        .padding(.vertical, 4)
    }

    var levelColor: Color {
        switch event.level {
        case .debug: return .secondary
        case .info: return .blue
        case .warning: return .orange
        case .error: return .red
        case .success: return .green
        }
    }
}
