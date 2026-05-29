import SwiftUI

#if canImport(UIKit)
import UIKit
typealias PlatformImage = UIImage
#elseif canImport(AppKit)
import AppKit
typealias PlatformImage = NSImage
#endif

extension Image {
    init?(data: Data?) {
        guard let data, let image = PlatformImage(data: data) else { return nil }
#if canImport(UIKit)
        self.init(uiImage: image)
#elseif canImport(AppKit)
        self.init(nsImage: image)
#endif
    }
}

enum ImageImporter {
    /// Re-encodes raw image data to a normalized JPEG so storage is consistent across
    /// HEIC, PNG, etc., and applies a sensible max dimension so CloudKit blobs stay reasonable.
    static func normalize(_ data: Data, maxDimension: CGFloat = 2048, quality: CGFloat = 0.82) -> Data? {
        guard let image = PlatformImage(data: data) else { return nil }
        let resized = resize(image, maxDimension: maxDimension)
        return jpegData(from: resized, quality: quality)
    }

    static func thumbnail(_ data: Data, maxDimension: CGFloat = 400, quality: CGFloat = 0.7) -> Data? {
        guard let image = PlatformImage(data: data) else { return nil }
        let resized = resize(image, maxDimension: maxDimension)
        return jpegData(from: resized, quality: quality)
    }

    private static func resize(_ image: PlatformImage, maxDimension: CGFloat) -> PlatformImage {
#if canImport(UIKit)
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxDimension else { return image }
        let scale = maxDimension / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
#elseif canImport(AppKit)
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxDimension else { return image }
        let scale = maxDimension / longest
        let newSize = NSSize(width: size.width * scale, height: size.height * scale)
        let newImage = NSImage(size: newSize)
        newImage.lockFocus()
        image.draw(
            in: NSRect(origin: .zero, size: newSize),
            from: NSRect(origin: .zero, size: size),
            operation: .copy,
            fraction: 1
        )
        newImage.unlockFocus()
        return newImage
#endif
    }

    private static func jpegData(from image: PlatformImage, quality: CGFloat) -> Data? {
#if canImport(UIKit)
        return image.jpegData(compressionQuality: quality)
#elseif canImport(AppKit)
        guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else {
            return nil
        }
        return rep.representation(using: .jpeg, properties: [.compressionFactor: quality])
#endif
    }
}
