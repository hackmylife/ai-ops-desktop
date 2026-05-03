import SwiftUI

enum SidebarSelection: Hashable {
    case all
    case status(TaskStatus)
    case kind(TaskKind)
    case settings
}

struct SidebarView: View {
    @EnvironmentObject var store: TaskStore
    @Binding var selection: SidebarSelection?

    var body: some View {
        List(selection: $selection) {
            Section("Tasks") {
                SidebarRow(
                    label: "All Tasks",
                    systemImage: "tray.2",
                    count: store.tasks.count,
                    value: SidebarSelection.all
                )

                ForEach([TaskStatus.inbox, .running, .awaitingInput, .done, .failed], id: \.self) { status in
                    let count = store.tasks(for: status).count
                    SidebarRow(
                        label: status.displayName,
                        systemImage: status.systemImage,
                        count: count,
                        value: SidebarSelection.status(status),
                        accentColor: status.color
                    )
                }
            }

            Section("By Kind") {
                ForEach(TaskKind.allCases) { kind in
                    let count = store.tasks(for: kind).count
                    SidebarRow(
                        label: kind.displayName,
                        systemImage: kind.systemImage,
                        count: count,
                        value: SidebarSelection.kind(kind)
                    )
                }
            }

            Section {
                SidebarRow(
                    label: "Settings",
                    systemImage: "gear",
                    count: nil,
                    value: SidebarSelection.settings
                )
            }
        }
        .listStyle(.sidebar)
        .frame(minWidth: 180)
    }
}

struct SidebarRow: View {
    let label: String
    let systemImage: String
    let count: Int?
    let value: SidebarSelection
    var accentColor: Color = .primary

    var body: some View {
        Label {
            HStack {
                Text(label)
                    .foregroundColor(accentColor == .primary ? .primary : accentColor)
                Spacer()
                if let count = count, count > 0 {
                    Text("\(count)")
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.secondary.opacity(0.2))
                        .clipShape(Capsule())
                }
            }
        } icon: {
            Image(systemName: systemImage)
                .foregroundColor(accentColor == .primary ? .accentColor : accentColor)
        }
        .tag(value)
    }
}
