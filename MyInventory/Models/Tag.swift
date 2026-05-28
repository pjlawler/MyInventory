import Foundation
import SwiftData

@Model
final class Tag {
    var name: String = ""
    var createdAt: Date = Date()

    var items: [Item]? = []

    init(name: String = "") {
        self.name = name
        self.createdAt = Date()
    }

    var itemCount: Int { (items ?? []).count }

    static func normalized(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
