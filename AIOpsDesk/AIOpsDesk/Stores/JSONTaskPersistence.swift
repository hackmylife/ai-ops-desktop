import Foundation

protocol TaskPersistenceProtocol {
    func loadTasks() throws -> [AITask]
    func saveTasks(_ tasks: [AITask]) throws
    func loadSettings() throws -> AppSettings
    func saveSettings(_ settings: AppSettings) throws
}

class JSONTaskPersistence: TaskPersistenceProtocol {
    private let tasksFileURL: URL
    private let settingsFileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(directory: URL) {
        self.tasksFileURL = directory.appendingPathComponent("tasks.json")
        self.settingsFileURL = directory.appendingPathComponent("settings.json")

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        // Ensure directory exists
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func loadTasks() throws -> [AITask] {
        guard FileManager.default.fileExists(atPath: tasksFileURL.path) else {
            return []
        }
        do {
            let data = try Data(contentsOf: tasksFileURL)
            return try decoder.decode([AITask].self, from: data)
        } catch {
            // Try to restore from backup
            let backupURL = tasksFileURL.appendingPathExtension("bak")
            if FileManager.default.fileExists(atPath: backupURL.path) {
                let data = try Data(contentsOf: backupURL)
                return try decoder.decode([AITask].self, from: data)
            }
            throw error
        }
    }

    func saveTasks(_ tasks: [AITask]) throws {
        // Write backup first if existing file is present
        if FileManager.default.fileExists(atPath: tasksFileURL.path) {
            let backupURL = tasksFileURL.appendingPathExtension("bak")
            try? FileManager.default.copyItem(at: tasksFileURL, to: backupURL)
        }
        let data = try encoder.encode(tasks)
        try data.write(to: tasksFileURL, options: .atomicWrite)
    }

    func loadSettings() throws -> AppSettings {
        guard FileManager.default.fileExists(atPath: settingsFileURL.path) else {
            return .default
        }
        do {
            let data = try Data(contentsOf: settingsFileURL)
            return try decoder.decode(AppSettings.self, from: data)
        } catch {
            return .default
        }
    }

    func saveSettings(_ settings: AppSettings) throws {
        let data = try encoder.encode(settings)
        try data.write(to: settingsFileURL, options: .atomicWrite)
    }
}
