import SwiftUI
import CoreGraphics

@MainActor
enum PDFReportBuilder {
    enum BuildError: Error {
        case couldNotCreatePDFContext
        case noItems
    }

    static func build(config: ReportConfig) throws -> URL {
        guard !config.items.isEmpty else { throw BuildError.noItems }

        let url = FileManager.default
            .temporaryDirectory
            .appendingPathComponent(config.safeFilename)

        if FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.removeItem(at: url)
        }

        let pageRect = CGRect(origin: .zero, size: config.pageSize)
        var mediaBox = pageRect

        let pdfInfo: CFDictionary = [
            kCGPDFContextTitle as String: config.title,
            kCGPDFContextCreator as String: "MyInventory"
        ] as CFDictionary

        guard let pdfContext = CGContext(url as CFURL, mediaBox: &mediaBox, pdfInfo) else {
            throw BuildError.couldNotCreatePDFContext
        }

        let itemPages = chunk(items: config.items, perPage: config.type.itemsPerPage)
        let totalPages = 1 + itemPages.count

        renderCoverPage(config: config, into: pdfContext, pageRect: pageRect)

        for (index, chunkItems) in itemPages.enumerated() {
            let pageNumber = index + 2
            renderItemsPage(
                items: chunkItems,
                pageNumber: pageNumber,
                totalPages: totalPages,
                config: config,
                into: pdfContext,
                pageRect: pageRect
            )
        }

        pdfContext.closePDF()
        return url
    }

    private static func chunk(items: [Item], perPage: Int) -> [[Item]] {
        guard perPage > 0 else { return [items] }
        var pages: [[Item]] = []
        var index = 0
        while index < items.count {
            let end = min(index + perPage, items.count)
            pages.append(Array(items[index..<end]))
            index = end
        }
        return pages
    }

    private static func renderCoverPage(
        config: ReportConfig,
        into pdfContext: CGContext,
        pageRect: CGRect
    ) {
        let view = ReportCoverPage(config: config)
        render(view: view, in: pdfContext, pageRect: pageRect)
    }

    private static func renderItemsPage(
        items: [Item],
        pageNumber: Int,
        totalPages: Int,
        config: ReportConfig,
        into pdfContext: CGContext,
        pageRect: CGRect
    ) {
        switch config.type {
        case .fullInventory:
            let view = FullInventoryItemsPage(
                items: items,
                pageNumber: pageNumber,
                totalPages: totalPages,
                config: config
            )
            render(view: view, in: pdfContext, pageRect: pageRect)
        case .insurance:
            let view = InsuranceItemsPage(
                items: items,
                pageNumber: pageNumber,
                totalPages: totalPages,
                config: config
            )
            render(view: view, in: pdfContext, pageRect: pageRect)
        }
    }

    private static func render<V: View>(
        view: V,
        in pdfContext: CGContext,
        pageRect: CGRect
    ) {
        let renderer = ImageRenderer(
            content: view.frame(width: pageRect.width, height: pageRect.height)
        )
        renderer.proposedSize = ProposedViewSize(width: pageRect.width, height: pageRect.height)
        renderer.render { _, drawIntoContext in
            pdfContext.beginPDFPage(nil)
            drawIntoContext(pdfContext)
            pdfContext.endPDFPage()
        }
    }
}
