import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers

struct DocumentsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: [SortDescriptor(\MyDocument.createdAt, order: .reverse)]) private var documents: [MyDocument]

    @State private var searchText: String = ""
    @State private var selectedKind: DocumentKind?
    @State private var viewingDocument: MyDocument?
    @State private var editingDocument: MyDocument?

    @State private var addingDocumentKind: DocumentKind?
    @State private var scannerKind: DocumentKind?
    @State private var cameraKind: DocumentKind?
    @State private var fileImporterKind: DocumentKind?
    @State private var showingFileImporter = false
    @State private var photoPickerKind: DocumentKind?
    @State private var showingPhotoPicker = false
    @State private var photoPickerItems: [PhotosPickerItem] = []

    var body: some View {
        content
            .navigationTitle("My Documents")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .searchable(text: $searchText, prompt: "Search documents")
            .toolbar { toolbarContent }
            .sheet(item: $viewingDocument) { doc in
                DocumentViewerView(
                    document: doc,
                    onReplace: { addingDocumentKind = doc.kind },
                    onDelete: { DocumentService.delete(doc, context: modelContext) }
                )
            }
            .sheet(item: $editingDocument) { doc in
                NavigationStack {
                    DocumentEditView(document: doc)
                }
            }
            .confirmationDialog(
                "Add \(addingDocumentKind?.displayName ?? "Document")",
                isPresented: Binding(
                    get: { addingDocumentKind != nil },
                    set: { if !$0 { addingDocumentKind = nil } }
                ),
                titleVisibility: .visible
            ) {
                if DocumentScannerAvailability.isSupported {
                    Button("Scan Document") {
                        let kind = addingDocumentKind
                        addingDocumentKind = nil
                        scannerKind = kind
                    }
                }
                if CameraImagePickerAvailability.isSupported {
                    Button("Take Photo") {
                        let kind = addingDocumentKind
                        addingDocumentKind = nil
                        cameraKind = kind
                    }
                }
                Button("Choose from Library") {
                    let kind = addingDocumentKind
                    addingDocumentKind = nil
                    photoPickerKind = kind
                    showingPhotoPicker = true
                }
                Button("Choose from Files") {
                    let kind = addingDocumentKind
                    addingDocumentKind = nil
                    fileImporterKind = kind
                    showingFileImporter = true
                }
            }
#if os(iOS)
            .sheet(item: $scannerKind) { kind in
                DocumentScannerView(
                    onScan: { data in
                        scannerKind = nil
                        DocumentService.ingest(
                            kind: kind,
                            data: data,
                            mimeType: "application/pdf",
                            item: nil,
                            context: modelContext
                        )
                    },
                    onCancel: { scannerKind = nil }
                )
                .ignoresSafeArea()
            }
            .sheet(item: $cameraKind) { kind in
                CameraImagePicker(
                    onCapture: { data in
                        cameraKind = nil
                        DocumentService.ingest(
                            kind: kind,
                            data: data,
                            mimeType: "image/jpeg",
                            item: nil,
                            context: modelContext
                        )
                    },
                    onCancel: { cameraKind = nil }
                )
                .ignoresSafeArea()
            }
#endif
            .photosPicker(
                isPresented: $showingPhotoPicker,
                selection: $photoPickerItems,
                maxSelectionCount: 1,
                matching: .images
            )
            .onChange(of: photoPickerItems) { _, newItems in
                processPickedPhoto(newItems)
            }
            .fileImporter(
                isPresented: $showingFileImporter,
                allowedContentTypes: [.pdf, .image]
            ) { result in
                let kind = fileImporterKind
                fileImporterKind = nil
                guard let kind, case .success(let url) = result,
                      let loaded = DocumentFileLoader.load(url: url) else { return }
                DocumentService.ingest(
                    kind: kind,
                    data: loaded.data,
                    mimeType: loaded.mimeType,
                    item: nil,
                    context: modelContext
                )
            }
    }

    @ViewBuilder
    private var content: some View {
        if documents.isEmpty {
            emptyState
        } else if filteredDocuments.isEmpty {
            ContentUnavailableView.search
        } else {
            List {
                ForEach(filteredDocuments) { doc in
                    Button {
                        viewingDocument = doc
                    } label: {
                        documentRow(doc)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button {
                            editingDocument = doc
                        } label: {
                            Label("Edit Details", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            DocumentService.delete(doc, context: modelContext)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
            .listStyle(.plain)
        }
    }

    private var filteredDocuments: [MyDocument] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return documents.filter { doc in
            if let selectedKind, doc.kind != selectedKind { return false }
            if query.isEmpty { return true }
            if doc.title.lowercased().contains(query) { return true }
            if doc.notes.lowercased().contains(query) { return true }
            if doc.kind.displayName.lowercased().contains(query) { return true }
            if let item = doc.item, item.name.lowercased().contains(query) { return true }
            return false
        }
    }

    private func documentRow(_ doc: MyDocument) -> some View {
        HStack(spacing: 12) {
            Image(systemName: doc.kind.symbolName)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(doc.title.isEmpty ? doc.kind.displayName : doc.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                HStack(spacing: 6) {
                    Text(doc.kind.displayName)
                    if let linked = doc.item {
                        Text("·").foregroundStyle(.tertiary)
                        Text(linked.name.isEmpty ? "Item" : linked.name)
                    }
                    Text("·").foregroundStyle(.tertiary)
                    Text(doc.isPDF ? "PDF" : "Image")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No documents yet", systemImage: "folder")
        } description: {
            Text("Add a birth certificate, warranty, vehicle title, or anything else worth keeping.")
        } actions: {
            Menu {
                ForEach(DocumentKind.allCases) { kind in
                    Button {
                        addingDocumentKind = kind
                    } label: {
                        Label("Add \(kind.displayName)", systemImage: kind.symbolName)
                    }
                }
            } label: {
                Label("Add Document", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
#if os(iOS)
        ToolbarItem(placement: .topBarLeading) {
            Menu {
                Button("All Kinds") { selectedKind = nil }
                Divider()
                ForEach(DocumentKind.allCases) { kind in
                    Button {
                        selectedKind = kind
                    } label: {
                        Label(kind.displayName, systemImage: kind.symbolName)
                    }
                }
            } label: {
                Image(systemName: "line.3.horizontal.decrease.circle")
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                ForEach(DocumentKind.allCases) { kind in
                    Button {
                        addingDocumentKind = kind
                    } label: {
                        Label("Add \(kind.displayName)", systemImage: kind.symbolName)
                    }
                }
            } label: {
                Image(systemName: "plus")
            }
        }
#else
        ToolbarItem {
            Menu {
                ForEach(DocumentKind.allCases) { kind in
                    Button {
                        addingDocumentKind = kind
                    } label: {
                        Label("Add \(kind.displayName)", systemImage: kind.symbolName)
                    }
                }
            } label: {
                Label("Add", systemImage: "plus")
            }
        }
#endif
    }

    private func processPickedPhoto(_ items: [PhotosPickerItem]) {
        guard let kind = photoPickerKind, let picker = items.first else { return }
        Task {
            do {
                let data = try await picker.loadTransferable(type: Data.self)
                await MainActor.run {
                    if let data {
                        DocumentService.ingest(
                            kind: kind,
                            data: data,
                            mimeType: "image/jpeg",
                            item: nil,
                            context: modelContext
                        )
                    }
                    photoPickerItems.removeAll()
                    photoPickerKind = nil
                }
            } catch {
                await MainActor.run {
                    photoPickerItems.removeAll()
                    photoPickerKind = nil
                }
            }
        }
    }
}
