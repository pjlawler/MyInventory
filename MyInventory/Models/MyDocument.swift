import Foundation
import SwiftData

@Model
final class MyDocument {
    var title: String = ""
    var kindRaw: String = DocumentKind.other.rawValue
    var data: Data = Data()
    var thumbnailData: Data? = nil
    var mimeType: String = ""
    var notes: String = ""
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    var item: Item? = nil

    init(
        title: String = "",
        kind: DocumentKind = .other,
        data: Data = Data(),
        thumbnailData: Data? = nil,
        mimeType: String = "",
        notes: String = ""
    ) {
        self.title = title
        self.kindRaw = kind.rawValue
        self.data = data
        self.thumbnailData = thumbnailData
        self.mimeType = mimeType
        self.notes = notes
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    var kind: DocumentKind {
        get { DocumentKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    var isPDF: Bool { mimeType == "application/pdf" }
}
