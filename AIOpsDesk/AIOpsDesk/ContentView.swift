import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: TaskStore
    @EnvironmentObject var dispatchService: DispatchService
    @EnvironmentObject var urlRouter: URLRouter

    @State private var sidebarSelection: SidebarSelection? = .all
    @State private var selectedTaskID: String?
    @State private var showNewTaskSheet = false
    @State private var rightPaneMode: RightPaneMode = .detail

    enum RightPaneMode {
        case detail
        case notificationCenter
    }

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $sidebarSelection)
                .environmentObject(store)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            showNewTaskSheet = true
                        } label: {
                            Image(systemName: "plus")
                        }
                        .help("New Task (⌘N)")
                        .keyboardShortcut("n", modifiers: .command)
                    }
                }
        } content: {
            if sidebarSelection == .settings {
                SettingsView()
                    .environmentObject(store)
            } else {
                TaskListView(
                    sidebarSelection: sidebarSelection,
                    selectedTaskID: $selectedTaskID
                )
                .environmentObject(store)
            }
        } detail: {
            if sidebarSelection == .settings {
                // Settings is shown in content panel
                Color.clear
            } else {
                rightPane
            }
        }
        .navigationTitle("AIOpsDesk")
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Picker("View", selection: $rightPaneMode) {
                    Label("Detail", systemImage: "doc.text").tag(RightPaneMode.detail)
                    Label("Notifications", systemImage: "bell").tag(RightPaneMode.notificationCenter)
                }
                .pickerStyle(.segmented)
                .help("Switch between task detail and notification center")
            }

            ToolbarItem(placement: .status) {
                HStack(spacing: 8) {
                    let attentionCount = store.needsAttentionTasks.count
                    if attentionCount > 0 {
                        Label("\(attentionCount) need attention", systemImage: "exclamationmark.circle.fill")
                            .foregroundColor(.orange)
                            .font(.caption)
                    }
                    let runningCount = store.runningTasks.count
                    if runningCount > 0 {
                        Label("\(runningCount) running", systemImage: "play.circle.fill")
                            .foregroundColor(.blue)
                            .font(.caption)
                    }
                }
            }
        }
        .sheet(isPresented: $showNewTaskSheet) {
            NewTaskView { task in
                selectedTaskID = task.id
                sidebarSelection = .all
            }
            .environmentObject(store)
        }
        .onReceive(NotificationCenter.default.publisher(for: .openTask)) { notification in
            if let taskID = notification.userInfo?["taskID"] as? String {
                selectedTaskID = taskID
                sidebarSelection = .all
                rightPaneMode = .detail
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }

    @ViewBuilder
    private var rightPane: some View {
        switch rightPaneMode {
        case .detail:
            if let taskID = selectedTaskID {
                TaskDetailView(taskID: taskID)
                    .environmentObject(store)
                    .environmentObject(dispatchService)
            } else {
                emptyDetailPlaceholder
            }
        case .notificationCenter:
            NotificationCenterView(selectedTaskID: $selectedTaskID)
                .environmentObject(store)
                .environmentObject(dispatchService)
        }
    }

    private var emptyDetailPlaceholder: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "sidebar.right")
                .font(.system(size: 48))
                .foregroundColor(.secondary.opacity(0.5))
            Text("Select a task to view details")
                .font(.title3)
                .foregroundColor(.secondary)
            Text("or click + to create a new task")
                .font(.body)
                .foregroundColor(.secondary.opacity(0.7))
            Button("New Task") {
                showNewTaskSheet = true
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 8)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
