import SwiftUI

struct EventLogView: View {
    let events: [TaskEvent]

    private var sortedEvents: [TaskEvent] {
        events.sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Event Log")
                .font(.headline)
                .padding(.bottom, 6)

            if events.isEmpty {
                Text("No events yet")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.vertical, 8)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(sortedEvents) { event in
                            EventRowView(event: event)
                        }
                    }
                }
                .frame(maxHeight: 240)
            }
        }
    }
}

struct EventRowView: View {
    let event: TaskEvent

    var levelColor: Color {
        switch event.level {
        case .debug: return .secondary
        case .info: return .blue
        case .warning: return .orange
        case .error: return .red
        case .success: return .green
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: event.level.systemImage)
                .font(.caption)
                .foregroundColor(levelColor)
                .frame(width: 14)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(event.message)
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer()
                }

                HStack {
                    Text(event.source.displayName)
                        .font(.caption2)
                        .foregroundColor(.secondary)

                    Spacer()

                    Text(event.createdAt, style: .relative)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 6)
        .background(event.isRead ? Color.clear : Color.accentColor.opacity(0.05))
        .cornerRadius(4)
    }
}
