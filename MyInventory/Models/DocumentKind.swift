import Foundation

enum DocumentKind: String, CaseIterable, Identifiable {
    case certificate
    case warranty
    case title
    case legal
    case receipt
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .certificate: return "Certificate"
        case .warranty: return "Warranty"
        case .title: return "Title"
        case .legal: return "Legal"
        case .receipt: return "Receipt"
        case .other: return "Other"
        }
    }

    var symbolName: String {
        switch self {
        case .certificate: return "rosette"
        case .warranty: return "checkmark.shield"
        case .title: return "doc.text"
        case .legal: return "scroll"
        case .receipt: return "doc.text.image"
        case .other: return "doc"
        }
    }
}
