import Foundation
import SwiftData

@Model
final class ItemPhoto {
    var kindRaw: String = PhotoKind.item.rawValue

    @Attribute(.externalStorage)
    var imageData: Data = Data()

    @Attribute(.externalStorage)
    var thumbnailData: Data? = nil

    var ocrText: String? = nil
    var sortIndex: Int = 0
    var createdAt: Date = Date()

    var item: Item?

    init(
        kind: PhotoKind = .item,
        imageData: Data,
        thumbnailData: Data? = nil,
        sortIndex: Int = 0
    ) {
        self.kindRaw = kind.rawValue
        self.imageData = imageData
        self.thumbnailData = thumbnailData
        self.sortIndex = sortIndex
        self.createdAt = Date()
    }

    var kind: PhotoKind {
        get { PhotoKind(rawValue: kindRaw) ?? .item }
        set { kindRaw = newValue.rawValue }
    }
}
