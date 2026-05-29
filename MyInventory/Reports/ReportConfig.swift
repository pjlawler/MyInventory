import Foundation

enum ReportType: String, CaseIterable, Identifiable {
    case fullInventory
    case insurance

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .fullInventory: return "Full Inventory"
        case .insurance: return "Insurance"
        }
    }

    var defaultTitle: String {
        switch self {
        case .fullInventory: return "Inventory Report"
        case .insurance: return "Insurance Inventory"
        }
    }

    var subtitle: String {
        switch self {
        case .fullInventory:
            return "Photos, descriptions, and pricing for every item."
        case .insurance:
            return "Item, serial, dates, and replacement values for claims."
        }
    }

    var itemsPerPage: Int {
        switch self {
        case .fullInventory: return 4
        case .insurance: return 12
        }
    }
}

struct ReportConfig {
    let type: ReportType
    let title: String
    let owner: String
    let filterDescription: String
    let items: [Item]
    let currencyCode: String
    let generatedAt: Date
    let pageSize: CGSize

    static let usLetter = CGSize(width: 612, height: 792)

    init(
        type: ReportType,
        title: String,
        owner: String = "",
        filterDescription: String,
        items: [Item],
        currencyCode: String = "USD",
        generatedAt: Date = Date(),
        pageSize: CGSize = ReportConfig.usLetter
    ) {
        self.type = type
        self.title = title
        self.owner = owner
        self.filterDescription = filterDescription
        self.items = items
        self.currencyCode = currencyCode
        self.generatedAt = generatedAt
        self.pageSize = pageSize
    }

    var purchaseTotal: Double {
        items.reduce(0) { $0 + $1.purchasePrice * Double($1.quantity) }
    }

    var replacementTotal: Double {
        items.reduce(0) { $0 + $1.replacementPrice * Double($1.quantity) }
    }

    var safeFilename: String {
        let base = title.isEmpty ? type.defaultTitle : title
        let cleaned = base.components(separatedBy: CharacterSet.alphanumerics.union(.whitespaces).inverted).joined()
        let trimmed = cleaned.trimmingCharacters(in: .whitespaces)
        let dateStamp = generatedAt.formatted(.iso8601.year().month().day())
        return "\(trimmed.replacingOccurrences(of: " ", with: "_"))_\(dateStamp).pdf"
    }
}
