import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers

struct ItemDetailView: View {
    @Bindable var item: Item
    @Environment(\.modelContext) private var modelContext
    @State private var showingEdit = false
    @State private var fullScreenPhoto: ItemPhoto?
    @State private var showingAppraisal = false

    @State private var addingDocumentKind: DocumentKind?
    @State private var scannerKind: DocumentKind?
    @State private var cameraKind: DocumentKind?
    @State private var fileImporterKind: DocumentKind?
    @State private var showingFileImporter = false
    @State private var photoPickerKind: DocumentKind?
    @State private var showingPhotoPicker = false
    @State private var photoPickerItems: [PhotosPickerItem] = []
    @State private var viewingDocument: MyDocument?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if !item.itemPhotos.isEmpty {
                    photoStrip(item.itemPhotos)
                }

                summarySection
                pricingSection
                appraisalCTA
                documentsSection

                if !item.modelNumber.isEmpty || !item.serialNumber.isEmpty || !item.vendor.isEmpty || item.purchaseDate != nil || item.warrantyExpires != nil {
                    identitySection
                }

                if !item.itemDescription.isEmpty || !item.notes.isEmpty {
                    notesSection
                }

                if !item.receiptPhotos.isEmpty {
                    Section {
                        photoStrip(item.receiptPhotos)
                    } header: {
                        sectionHeader("Receipts", icon: "doc.text.image")
                    }
                }

                if !item.tagList.isEmpty {
                    Section {
                        FlexibleWrap(items: item.tagList) { tag in
                            TagChipView(name: tag.name, color: tag.color)
                        }
                    } header: {
                        sectionHeader("Tags", icon: "tag")
                    }
                }
            }
            .padding()
        }
        .navigationTitle(item.name.isEmpty ? "Untitled Item" : item.name)
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") { showingEdit = true }
            }
        }
        .sheet(isPresented: $showingEdit) {
            NavigationStack {
                ItemEditView(mode: .edit(item))
            }
        }
        .sheet(item: $fullScreenPhoto) { photo in
            PhotoViewer(photo: photo)
        }
        .sheet(isPresented: $showingAppraisal) {
            AppraisalDetailView(item: item)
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
                    ingest(kind: kind, data: data, mimeType: "application/pdf")
                },
                onCancel: { scannerKind = nil }
            )
            .ignoresSafeArea()
        }
        .sheet(item: $cameraKind) { kind in
            CameraImagePicker(
                onCapture: { data in
                    cameraKind = nil
                    ingest(kind: kind, data: data, mimeType: "image/jpeg")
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
            ingest(kind: kind, data: loaded.data, mimeType: loaded.mimeType)
        }
        .sheet(item: $viewingDocument) { doc in
            DocumentViewerView(
                document: doc,
                onReplace: { addingDocumentKind = doc.kind },
                onDelete: { deleteDocument(doc) }
            )
        }
    }

    private var documentsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Documents", icon: "folder")
            documentSlotRow(kind: .certificate, document: item.certificateDocument)
            documentSlotRow(kind: .warranty, document: item.warrantyDocument)
        }
    }

    private func documentSlotRow(kind: DocumentKind, document: MyDocument?) -> some View {
        Button {
            if let document {
                viewingDocument = document
            } else {
                addingDocumentKind = kind
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: kind.symbolName)
                    .font(.title3)
                    .foregroundStyle(.tint)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(kind.displayName)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(slotSubtitle(kind: kind, document: document))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                if document == nil {
                    Image(systemName: "plus.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(12)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private func slotSubtitle(kind: DocumentKind, document: MyDocument?) -> String {
        if let document {
            let label = document.isPDF ? "PDF" : "Image"
            return document.title.isEmpty ? label : "\(label) · \(document.title)"
        }
        return "Add a \(kind.displayName.lowercased())"
    }

    private func ingest(kind: DocumentKind, data: Data, mimeType: String) {
        DocumentService.ingest(
            kind: kind,
            data: data,
            mimeType: mimeType,
            item: item,
            context: modelContext
        )
    }

    private func deleteDocument(_ document: MyDocument) {
        DocumentService.delete(document, context: modelContext)
    }

    private func processPickedPhoto(_ items: [PhotosPickerItem]) {
        guard let kind = photoPickerKind, let picker = items.first else { return }
        Task {
            do {
                let data = try await picker.loadTransferable(type: Data.self)
                await MainActor.run {
                    if let data {
                        ingest(kind: kind, data: data, mimeType: "image/jpeg")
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

    private var appraisalCTA: some View {
        Button {
            showingAppraisal = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.title3)
                    .foregroundStyle(.purple)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("AI Appraisal")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(appraisalCTASubtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(12)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private var appraisalCTASubtitle: String {
        guard item.hasAppraisal, let date = item.appraisalDate else {
            return "Estimate this item's value with AI"
        }
        let currency = item.appraisalCurrencyCode.isEmpty ? item.currencyCode : item.appraisalCurrencyCode
        let amount = item.appraisalEstimatedValue.formatted(.currency(code: currency))
        return "\(amount) · \(date.formatted(date: .abbreviated, time: .omitted))"
    }

    private func photoStrip(_ photos: [ItemPhoto]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(photos) { photo in
                    Button {
                        fullScreenPhoto = photo
                    } label: {
                        PhotoThumbnail(data: photo.imageData, size: 140, cornerRadius: 12)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let category = item.category {
                Label(category.name, systemImage: category.symbolName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if let location = item.location {
                Label(location.name, systemImage: "mappin.and.ellipse")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 12) {
                infoChip(title: "Qty", value: "\(item.quantity)")
                infoChip(title: "Condition", value: item.condition.displayName)
            }
        }
    }

    private var pricingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Value", icon: "dollarsign.circle")
            currentValueCard
            HStack(spacing: 12) {
                priceCard(title: "Purchase", amount: item.purchasePrice, code: item.currencyCode)
                priceCard(title: "Replacement", amount: item.replacementPrice, code: item.currencyCode) {
                    if item.hasAppraisal {
                        Button {
                            applyAppraisalAsReplacementValue()
                        } label: {
                            Image(systemName: "sparkles")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }
        }
    }

    private func applyAppraisalAsReplacementValue() {
        guard item.hasAppraisal else { return }
        item.replacementPrice = item.appraisalReplacementValue
        item.updatedAt = Date()
        try? modelContext.save()
    }

    private var currentValueCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Current Value")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if item.hasAppraisal {
                    Button {
                        applyAppraisalAsCurrentValue()
                    } label: {
                        Label("Use AI", systemImage: "sparkles")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            Text(item.currentValue, format: .currency(code: item.currencyCode))
                .font(.largeTitle.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
    }

    private func applyAppraisalAsCurrentValue() {
        guard item.hasAppraisal else { return }
        item.currentValue = item.appraisalEstimatedValue
        item.updatedAt = Date()
        try? modelContext.save()
    }

    private var identitySection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Details", icon: "info.circle")
                .padding(.bottom, 8)
            VStack(alignment: .leading, spacing: 6) {
                if !item.modelNumber.isEmpty {
                    detailRow(label: "Model", value: item.modelNumber)
                }
                if !item.serialNumber.isEmpty {
                    detailRow(label: "Serial", value: item.serialNumber)
                }
                if !item.vendor.isEmpty {
                    detailRow(label: "Vendor", value: item.vendor)
                }
                if let date = item.purchaseDate {
                    detailRow(label: "Purchased", value: date.formatted(date: .abbreviated, time: .omitted))
                }
                if let date = item.warrantyExpires {
                    detailRow(label: "Warranty Expires", value: date.formatted(date: .abbreviated, time: .omitted))
                }
            }
        }
    }

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Description & Notes", icon: "text.alignleft")
                .padding(.bottom, 8)
            if !item.itemDescription.isEmpty {
                Text(item.itemDescription)
                    .font(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !item.notes.isEmpty {
                Text(item.notes)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.top, item.itemDescription.isEmpty ? 0 : 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func sectionHeader(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.headline)
            .foregroundStyle(.primary)
    }

    private func infoChip(title: String, value: String) -> some View {
        HStack(spacing: 4) {
            Text(title).foregroundStyle(.secondary)
            Text(value).fontWeight(.semibold)
        }
        .font(.caption)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color.secondary.opacity(0.12), in: Capsule())
    }

    private func priceCard<Accessory: View>(
        title: String,
        amount: Double,
        code: String,
        @ViewBuilder accessory: () -> Accessory = { EmptyView() }
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                accessory()
            }
            Text(amount, format: .currency(code: code))
                .font(.title3.weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    private func detailRow(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }
}

private struct PhotoViewer: View {
    let photo: ItemPhoto
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let image = Image(data: photo.imageData) {
                image
                    .resizable()
                    .scaledToFit()
            } else {
                Text("Image unavailable").foregroundStyle(.white)
            }
            VStack {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title)
                            .foregroundStyle(.white, .black.opacity(0.4))
                    }
                    .padding()
                }
                Spacer()
            }
        }
    }
}

struct FlexibleWrap<Item: Identifiable, Content: View>: View {
    let items: [Item]
    @ViewBuilder let content: (Item) -> Content

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(items) { item in
                content(item)
            }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var rowWidth: CGFloat = 0
        var totalHeight: CGFloat = 0
        var rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if rowWidth + size.width > width {
                totalHeight += rowHeight + spacing
                rowWidth = 0
                rowHeight = 0
            }
            rowWidth += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        totalHeight += rowHeight
        return CGSize(width: width.isFinite ? width : rowWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
