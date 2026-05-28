import Foundation
import SwiftData

@Model
final class InventoryCategory {
    var name: String = ""
    var symbolName: String = "tag"
    var sortIndex: Int = 0
    var createdAt: Date = Date()

    @Relationship(inverse: \Item.category)
    var items: [Item]? = []

    init(name: String = "", symbolName: String = "tag", sortIndex: Int = 0) {
        self.name = name
        self.symbolName = symbolName
        self.sortIndex = sortIndex
        self.createdAt = Date()
    }

    var itemCount: Int { (items ?? []).count }
}
