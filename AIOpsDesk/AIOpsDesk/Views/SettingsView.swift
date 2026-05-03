import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: TaskStore
    @State private var settings: AppSettings = .default

    var dataDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("AIOpsDesk")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Settings")
                    .font(.largeTitle.bold())
                    .padding(.bottom, 4)

                // Notifications
                SettingsSection("Notifications") {
                    Toggle("Enable Local Notifications", isOn: $settings.enableLocalNotifications)
                    Toggle("Enable URL Scheme Callbacks", isOn: $settings.enableURLSchemeCallbacks)
                }

                // Dispatch
                SettingsSection("Dispatch") {
                    Toggle("Require Confirmation Before Dispatch", isOn: $settings.requireConfirmationBeforeDispatch)
                    Toggle("Copy Instruction to Clipboard by Default", isOn: $settings.copyInstructionToClipboardByDefault)

                    Divider()

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Terminal App")
                            .font(.subheadline)
                        Picker("Terminal App", selection: $settings.terminalApp) {
                            ForEach(TerminalApp.allCases) { app in
                                Text(app.displayName).tag(app)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        if settings.terminalApp == .iterm2 {
                            Text("iTerm2 support is planned for a future version.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Browser App")
                            .font(.subheadline)
                        Picker("Browser App", selection: $settings.browserApp) {
                            ForEach(BrowserApp.allCases) { app in
                                Text(app.displayName).tag(app)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                }

                // Chrome
                SettingsSection("Chrome Automation") {
                    Toggle("Enable Auto-Paste to Chrome (Experimental)", isOn: $settings.enableChromePaste)
                    Text("When enabled, instructions will be automatically pasted into Chrome's active input. Requires Accessibility permission.")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Toggle("Enable Clipboard Fallback", isOn: $settings.enableClipboardFallback)
                    Text("When Terminal instruction send fails, fall back to clipboard copy.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Task ID
                SettingsSection("Task ID Format") {
                    HStack {
                        Text("ID Digits")
                        Spacer()
                        Stepper(value: $settings.idDigits, in: 2...5) {
                            Text("\(settings.idDigits)")
                                .monospacedDigit()
                        }
                    }
                    Text("Example: C-\(String(format: "%0\(settings.idDigits)d", 1))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                }

                // Stale detection
                SettingsSection("Stale Task Detection") {
                    HStack {
                        Text("Stale Running Threshold")
                        Spacer()
                        Stepper(value: $settings.staleRunningTaskMinutes, in: 5...240, step: 5) {
                            Text("\(settings.staleRunningTaskMinutes) min")
                        }
                    }
                    Text("Tasks running longer than this threshold will trigger a stale notification.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Data
                SettingsSection("Data") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Storage Location")
                            .font(.subheadline)
                        Text(dataDirectory.path)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                            .foregroundColor(.secondary)

                        HStack {
                            Button("Open in Finder") {
                                NSWorkspace.shared.open(dataDirectory)
                            }
                            .buttonStyle(.bordered)

                            Button("Export Data") {
                                exportData()
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }

                // Apply button
                HStack {
                    Spacer()
                    Button("Save Settings") {
                        store.updateSettings(settings)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(20)
        }
        .onAppear {
            settings = store.settings
        }
        .onChange(of: store.settings) { _, newSettings in
            settings = newSettings
        }
    }

    private func exportData() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "aiopsdesk-export-\(Date().formatted(.iso8601)).json"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                encoder.dateEncodingStrategy = .iso8601
                let data = try encoder.encode(store.tasks)
                try data.write(to: url, options: .atomicWrite)
            } catch {
                print("[Settings] Export failed: \(error)")
            }
        }
    }
}

struct SettingsSection<Content: View>: View {
    let title: String
    let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
            VStack(alignment: .leading, spacing: 8) {
                content
            }
            .padding(12)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(8)
        }
    }
}
