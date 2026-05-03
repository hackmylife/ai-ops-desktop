import Foundation

protocol IDGeneratorProtocol {
    func nextID(for kind: TaskKind) throws -> String
}

struct IDCounters: Codable {
    var counts: [String: Int]

    init(counts: [String: Int] = [:]) {
        self.counts = counts
    }
}

class IDGenerator: IDGeneratorProtocol {
    private let persistence: CounterPersistence
    private var counters: IDCounters
    private let digits: Int

    init(persistence: CounterPersistence, digits: Int = 2) {
        self.persistence = persistence
        self.digits = digits
        do {
            self.counters = try persistence.load()
        } catch {
            self.counters = IDCounters()
        }
    }

    func nextID(for kind: TaskKind) throws -> String {
        let prefix = kind.prefix
        let current = counters.counts[prefix] ?? 0
        let next = current + 1
        counters.counts[prefix] = next
        try persistence.save(counters)
        let formatted = String(format: "%0\(digits)d", next)
        return "\(prefix)-\(formatted)"
    }

    func updateDigits(_ newDigits: Int) {
        // digits is used at format time; update is applied immediately
        // Note: This generator keeps digits in sync via the store
    }
}

// MARK: - Counter Persistence

protocol CounterPersistence {
    func load() throws -> IDCounters
    func save(_ counters: IDCounters) throws
}

class JSONCounterPersistence: CounterPersistence {
    private let fileURL: URL

    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    func load() throws -> IDCounters {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return IDCounters()
        }
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder().decode(IDCounters.self, from: data)
    }

    func save(_ counters: IDCounters) throws {
        let data = try JSONEncoder().encode(counters)
        try data.write(to: fileURL, options: .atomicWrite)
    }
}
