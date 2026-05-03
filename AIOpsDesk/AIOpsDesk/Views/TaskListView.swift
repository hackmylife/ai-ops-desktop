import SwiftUI

struct TaskListView: View {
    @EnvironmentObject var store: TaskStore
    let sidebarSelection: SidebarSelection?
    @Binding var selectedTaskID: String?

    var filteredTasks: [AITask] {
        switch sidebarSelection {
        case .all, nil:
            return store.sortedTasks
        case .status(let status):
            return store.tasks(for: status)
        case .kind(let kind):
            return store.tasks(for: kind)
        case .settings:
            return []
        }
    }

    var listTitle: String {
        switch sidebarSelection {
        case .all, nil: return "All Tasks"
        case .status(let s): return s.displayName
        case .kind(let k): return k.displayName
        case .settings: return "Settings"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text(listTitle)
                    .font(.headline)
                Spacer()
                Text("\(filteredTasks.count) tasks")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(NSColor.windowBackgroundColor))

            Divider()

            if filteredTasks.isEmpty {
                emptyState
            } else {
                List(filteredTasks, id: \.id, selection: $selectedTaskID) { task in
                    TaskRowView(task: task)
                        .tag(task.id)
                }
                .listStyle(.inset)
            }
        }
        .frame(minWidth: 260)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "tray")
                .font(.largeTitle)
                .foregroundColor(.secondary)
            Text("No tasks")
                .foregroundColor(.secondary)
            Spacer()
        }
    }
}

struct TaskRowView: View {
    let task: AITask

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(task.id)
                    .font(.caption.monospaced())
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.1))
                    .cornerRadius(4)

                Spacer()

                StatusBadge(status: task.status)
            }

            Text(task.title)
                .font(.body)
                .lineLimit(1)

            HStack(spacing: 6) {
                Label(task.kind.displayName, systemImage: task.kind.systemImage)
                    .font(.caption)
                    .foregroundColor(.secondary)

                Spacer()

                if task.unreadEventCount > 0 {
                    Text("\(task.unreadEventCount)")
                        .font(.caption2.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.accentColor)
                        .clipShape(Capsule())
                }

                Text(task.updatedAt, style: .relative)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            // Dispatch target icons
            if !task.dispatches.isEmpty {
                HStack(spacing: 4) {
                    if task.dispatches.contains(where: { $0.target == .terminal || $0.target == .terminalAndChrome }) {
                        Image(systemName: "terminal")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    if task.dispatches.contains(where: { $0.target == .chrome || $0.target == .terminalAndChrome }) {
                        Image(systemName: "globe")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

struct StatusBadge: View {
    let status: TaskStatus

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: status.systemImage)
            Text(status.displayName)
        }
        .font(.caption2)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(status.color.opacity(0.15))
        .foregroundColor(status.color)
        .cornerRadius(4)
    }
}
