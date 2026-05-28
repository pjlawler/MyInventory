import Foundation
import SwiftData

@Model
final class InventoryLocation {
    var name: String = ""
    var sortIndex: Int = 0
    var createdAt: Date = Date()

    @Relationship(inverse: \Item.location)
    var items: [Item]? = []

    init(name: String = "", sortIndex: Int = 0) {
        self.name = name
        self.sortIndex = sortIndex
        self.createdAt = Date()
    }

    var itemCount: Int { (items ?? []).count }
}
