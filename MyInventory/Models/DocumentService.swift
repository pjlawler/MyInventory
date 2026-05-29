import Foundation
import SwiftData

/// Centralizes the "ingest raw bytes → MyDocument" pipeline so the Item slot
/// flow and the standalone Documents library don't drift apart. Normalizes
/// images to JPEG, builds a thumbnail, optionally replaces an existing
/// slot document on the same item, and saves.
enum DocumentService {
    @MainActor
    @discardableResult
    static func ingest(
        kind: DocumentKind,
        data: Data,
        mimeType: String,
        item: Item? = nil,
        replaceExistingOnItem: Bool = true,
        context: ModelContext
    ) -> MyDocument {
        let normalizedData: Data
        let normalizedMime: String
        if mimeType.hasPrefix("image/"), let normalized = ImageImporter.normalize(data) {
            normalizedData = normalized
            normalizedMime = "image/jpeg"
        } else {
            normalizedData = data
            normalizedMime = mimeType
        }
        let thumb = DocumentThumbnailRenderer.thumbnail(data: normalizedData, mimeType: normalizedMime)

        if let item, replaceExistingOnItem {
            for existing in (item.documents ?? []).filter({ $0.kind == kind }) {
                context.delete(existing)
            }
        }

        let defaultTitle: String = {
            if let item {
                let stem = item.name.isEmpty ? "Item" : item.name
                return "\(kind.displayName) for \(stem)"
            }
            return kind.displayName
        }()

        let document = MyDocument(
            title: defaultTitle,
            kind: kind,
            data: normalizedData,
            thumbnailData: thumb,
            mimeType: normalizedMime
        )
        document.item = item
        context.insert(document)
        if let item { item.updatedAt = Date() }
        try? context.save()
        return document
    }

    @MainActor
    static func delete(_ document: MyDocument, context: ModelContext) {
        let owningItem = document.item
        context.delete(document)
        if let owningItem { owningItem.updatedAt = Date() }
        try? context.save()
    }
}
