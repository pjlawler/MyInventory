import Foundation
import SwiftData

@Model
final class Tag {
    var name: String = ""
    var colorRaw: String = TagColor.blue.rawValue
    var createdAt: Date = Date()

    var items: [Item]? = []

    init(name: String = "", color: TagColor = .blue) {
        self.name = name
        self.colorRaw = color.rawValue
        self.createdAt = Date()
    }

    var color: TagColor {
        get { TagColor(rawValue: colorRaw) ?? .blue }
        set { colorRaw = newValue.rawValue }
    }

    var itemCount: Int { (items ?? []).count }

    static func normalized(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
