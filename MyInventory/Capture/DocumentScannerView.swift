import SwiftUI

enum DocumentScannerAvailability {
    static var isSupported: Bool {
#if os(iOS)
        if #available(iOS 13, *) {
            return DocumentScannerSupport.isSupported
        }
        return false
#else
        return false
#endif
    }
}

#if os(iOS)
import VisionKit
import PDFKit

private enum DocumentScannerSupport {
    @available(iOS 13, *)
    static var isSupported: Bool { VNDocumentCameraViewController.isSupported }
}

struct DocumentScannerView: UIViewControllerRepresentable {
    let onScan: (Data) -> Void
    let onCancel: () -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onScan: onScan, onCancel: onCancel)
    }

    @MainActor
    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onScan: (Data) -> Void
        let onCancel: () -> Void

        init(onScan: @escaping (Data) -> Void, onCancel: @escaping () -> Void) {
            self.onScan = onScan
            self.onCancel = onCancel
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            let pdf = PDFDocument()
            for i in 0..<scan.pageCount {
                let image = scan.imageOfPage(at: i)
                if let page = PDFPage(image: image) {
                    pdf.insert(page, at: pdf.pageCount)
                }
            }
            if let data = pdf.dataRepresentation() {
                onScan(data)
            } else {
                onCancel()
            }
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onCancel()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: any Error) {
            onCancel()
        }
    }
}
#endif
