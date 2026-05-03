import Foundation

enum TaskKind: String, Codable, CaseIterable, Identifiable {
    case aiCoding = "aiCoding"
    case research = "research"
    case report = "report"
    case manualWork = "manualWork"
    case other = "other"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .aiCoding: return "AI Coding"
        case .research: return "Research"
        case .report: return "Report"
        case .manualWork: return "Manual Work"
        case .other: return "Other"
        }
    }

    var prefix: String {
        switch self {
        case .aiCoding: return "C"
        case .research: return "R"
        case .report: return "P"
        case .manualWork: return "M"
        case .other: return "T"
        }
    }

    var systemImage: String {
        switch self {
        case .aiCoding: return "chevron.left.forwardslash.chevron.right"
        case .research: return "magnifyingglass"
        case .report: return "doc.text"
        case .manualWork: return "hand.raised"
        case .other: return "square.grid.2x2"
        }
    }
}
