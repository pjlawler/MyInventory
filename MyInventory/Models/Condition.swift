import Foundation

enum Condition: String, CaseIterable, Identifiable, Codable, Sendable {
    case new
    case excellent
    case good
    case fair
    case poor
    case damaged

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .new: return "New"
        case .excellent: return "Excellent"
        case .good: return "Good"
        case .fair: return "Fair"
        case .poor: return "Poor"
        case .damaged: return "Damaged"
        }
    }
}
