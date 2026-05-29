import SwiftUI
import PDFKit

struct DocumentViewerView: View {
    let document: MyDocument
    var onReplace: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var showingDeleteConfirm = false

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(document.title.isEmpty ? document.kind.displayName : document.title)
#if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
#endif
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                    if onReplace != nil || onDelete != nil {
                        ToolbarItem(placement: .secondaryAction) {
                            Menu {
                                if let onReplace {
                                    Button {
                                        dismiss()
                                        onReplace()
                                    } label: {
                                        Label("Replace…", systemImage: "arrow.triangle.2.circlepath")
                                    }
                                }
                                if onDelete != nil {
                                    Button(role: .destructive) {
                                        showingDeleteConfirm = true
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                            } label: {
                                Image(systemName: "ellipsis.circle")
                            }
                        }
                    }
                }
                .confirmationDialog(
                    "Delete this document?",
                    isPresented: $showingDeleteConfirm,
                    titleVisibility: .visible
                ) {
                    Button("Delete", role: .destructive) {
                        dismiss()
                        onDelete?()
                    }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if document.isPDF {
            PDFPreview(data: document.data)
                .ignoresSafeArea(edges: .bottom)
        } else if let image = Image(data: document.data) {
            ScrollView([.vertical, .horizontal]) {
                image
                    .resizable()
                    .scaledToFit()
                    .padding()
            }
        } else {
            ContentUnavailableView(
                "Cannot display document",
                systemImage: "doc.questionmark"
            )
        }
    }
}

struct PDFPreview: View {
    let data: Data

    var body: some View {
#if os(iOS)
        PDFPreviewRepresentable(data: data)
#else
        ContentUnavailableView(
            "PDF preview is available on iPhone and iPad",
            systemImage: "doc.text"
        )
#endif
    }
}

#if os(iOS)
import UIKit

private struct PDFPreviewRepresentable: UIViewRepresentable {
    let data: Data

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.document = PDFDocument(data: data)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document?.dataRepresentation() != data {
            uiView.document = PDFDocument(data: data)
        }
    }
}
#endif
