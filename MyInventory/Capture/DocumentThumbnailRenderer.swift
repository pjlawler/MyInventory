import Foundation
import PDFKit

#if canImport(UIKit)
import UIKit
#endif

/// Builds a small JPEG thumbnail from a stored document, picking the right
/// rendering path based on mime type. Returns nil if the data can't be decoded.
enum DocumentThumbnailRenderer {
    static func thumbnail(data: Data, mimeType: String, maxDimension: CGFloat = 400) -> Data? {
        if mimeType == "application/pdf" {
            return pdfThumbnail(data: data, maxDimension: maxDimension)
        }
        return ImageImporter.thumbnail(data, maxDimension: maxDimension)
    }

    private static func pdfThumbnail(data: Data, maxDimension: CGFloat) -> Data? {
#if canImport(UIKit)
        guard let pdf = PDFDocument(data: data),
              let firstPage = pdf.page(at: 0) else { return nil }
        let bounds = firstPage.bounds(for: .mediaBox)
        guard bounds.width > 0, bounds.height > 0 else { return nil }

        let scale = min(maxDimension / bounds.width, maxDimension / bounds.height, 1.0)
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { ctx in
            UIColor.white.setFill()
            ctx.cgContext.fill(CGRect(origin: .zero, size: size))
            ctx.cgContext.translateBy(x: 0, y: size.height)
            ctx.cgContext.scaleBy(x: scale, y: -scale)
            firstPage.draw(with: .mediaBox, to: ctx.cgContext)
        }
        return image.jpegData(compressionQuality: 0.7)
#else
        return nil
#endif
    }
}
