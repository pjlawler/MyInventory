import Foundation

enum PhotoKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case item
    case receipt

    var id: String { rawValue }
}
