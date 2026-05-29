import Foundation

/// Reads the bytes of a user-picked file (e.g. from `.fileImporter`) and infers
/// a sensible mime type from the extension. Handles security-scoped resource
/// access so the read succeeds for files outside the app sandbox.
enum DocumentFileLoader {
    static func load(url: URL) -> (data: Data, mimeType: String)? {
        let didStart = url.startAccessingSecurityScopedResource()
        defer { if didStart { url.stopAccessingSecurityScopedResource() } }

        guard let data = try? Data(contentsOf: url) else { return nil }

        let ext = url.pathExtension.lowercased()
        let mime: String
        switch ext {
        case "pdf": mime = "application/pdf"
        case "jpg", "jpeg": mime = "image/jpeg"
        case "png": mime = "image/png"
        case "heic": mime = "image/heic"
        case "tiff", "tif": mime = "image/tiff"
        default: mime = "application/octet-stream"
        }
        return (data, mime)
    }
}
