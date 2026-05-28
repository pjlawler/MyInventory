import SwiftUI
import SwiftData
import PhotosUI

enum ItemEditMode {
    case create
    case edit(Item)
}

struct ItemEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: [SortDescriptor(\InventoryLocation.sortIndex)]) private var locations: [InventoryLocation]
    @Query(sort: [SortDescriptor(\InventoryCategory.sortIndex)]) private var categories: [InventoryCategory]
    @Query(sort: [SortDescriptor(\Tag.name)]) private var allTags: [Tag]

    let mode: ItemEditMode

    @State private var name: String = ""
    @State private var itemDescription: String = ""
    @State private var modelNumber: String = ""
    @State private var serialNumber: String = ""
    @State private var quantity: Int = 1
    @State private var condition: Condition = .excellent
    @State private var purchasePrice: Double = 0
    @State private var replacementPrice: Double = 0
    @State private var currencyCode: String = Locale.current.currency?.identifier ?? "USD"
    @State private var hasPurchaseDate: Bool = false
    @State private var purchaseDate: Date = Date()
    @State private var vendor: String = ""
    @State private var hasWarranty: Bool = false
    @State private var warrantyExpires: Date = Date()
    @State private var notes: String = ""

    @State private var locationID: PersistentIdentifier?
    @State private var categoryID: PersistentIdentifier?
    @State private var tagNames: [String] = []
    @State private var newTagText: String = ""
    @State private var barcode: String = ""

    @State private var itemPhotoData: [Data] = []
    @State private var receiptPhotoData: [Data] = []

    @State private var itemPickerItems: [PhotosPickerItem] = []
    @State private var receiptPickerItems: [PhotosPickerItem] = []
    @State private var isImporting: Bool = false
    @State private var importError: String?

    @State private var addPhotoTarget: PhotoTarget?
    @State private var cameraTarget: PhotoTarget?
    @State private var showingItemPicker: Bool = false
    @State private var showingReceiptPicker: Bool = false

    @State private var showingBarcodeScanner = false
    @State private var ocrCandidate: ReceiptCandidate?
    @State private var isRunningOCR = false

    var body: some View {
        Form {
            basicsSection
            photosSection
            receiptSection
            identitySection
            organizationSection
            valueSection
            tagsSection
            notesSection
        }
        .navigationTitle(isEditing ? "Edit Item" : "New Item")
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .task {
            loadIfNeeded()
        }
        .onChange(of: itemPickerItems) { _, newItems in
            Task { await importPhotos(newItems, target: .item) }
        }
        .onChange(of: receiptPickerItems) { _, newItems in
            Task { await importPhotos(newItems, target: .receipt) }
        }
        .alert("Couldn't import photo", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
            Button("OK", role: .cancel) { importError = nil }
        } message: {
            Text(importError ?? "")
        }
        .overlay {
            if isImporting {
                ProgressView("Importing photos…")
                    .padding(20)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .sheet(isPresented: $showingBarcodeScanner) {
            BarcodeScannerSheet { code in
                barcode = code
            }
        }
        .sheet(item: $ocrCandidate) { candidate in
            ReceiptCandidateSheet(
                candidate: candidate,
                currencyCode: currencyCode,
                onApply: applyOCR
            )
        }
        .confirmationDialog(
            "Add photo",
            isPresented: Binding(
                get: { addPhotoTarget != nil },
                set: { if !$0 { addPhotoTarget = nil } }
            ),
            titleVisibility: .visible
        ) {
            if CameraImagePickerAvailability.isSupported {
                Button("Take Photo") {
                    cameraTarget = addPhotoTarget
                    addPhotoTarget = nil
                }
            }
            Button("Choose from Library") {
                let target = addPhotoTarget
                addPhotoTarget = nil
                if let target { presentLibrary(for: target) }
            }
        }
        .photosPicker(
            isPresented: $showingItemPicker,
            selection: $itemPickerItems,
            maxSelectionCount: 10,
            matching: .images
        )
        .photosPicker(
            isPresented: $showingReceiptPicker,
            selection: $receiptPickerItems,
            maxSelectionCount: 10,
            matching: .images
        )
#if os(iOS)
        .sheet(item: $cameraTarget) { target in
            CameraImagePicker(
                onCapture: { data in
                    cameraTarget = nil
                    Task { await importCapturedPhoto(data, target: target) }
                },
                onCancel: { cameraTarget = nil }
            )
            .ignoresSafeArea()
        }
#endif
    }

    private var isEditing: Bool {
        if case .edit = mode { return true } else { return false }
    }

    @ViewBuilder
    private var basicsSection: some View {
        Section("Basics") {
            TextField("Name", text: $name)
            TextField("Description", text: $itemDescription, axis: .vertical)
                .lineLimit(2...5)
        }
    }

    @ViewBuilder
    private var photosSection: some View {
        Section("Photos") {
            photoRow(
                label: "Item photos",
                data: $itemPhotoData,
                target: .item
            )
        }
    }

    @ViewBuilder
    private var receiptSection: some View {
        Section("Receipt") {
            photoRow(
                label: "Receipt photos",
                data: $receiptPhotoData,
                target: .receipt
            )
            Button {
                runReceiptOCR()
            } label: {
                HStack {
                    Label("Detect vendor / date / price from receipt", systemImage: "text.viewfinder")
                    Spacer()
                    if isRunningOCR { ProgressView() }
                }
            }
            .disabled(receiptPhotoData.isEmpty || isRunningOCR)
        }
    }

    @ViewBuilder
    private var identitySection: some View {
        Section("Identity") {
            TextField("Model number", text: $modelNumber)
#if os(iOS)
                .textInputAutocapitalization(.characters)
#endif
            TextField("Serial number", text: $serialNumber)
#if os(iOS)
                .textInputAutocapitalization(.characters)
#endif
            HStack {
                TextField("Barcode (UPC/EAN/QR)", text: $barcode)
#if os(iOS)
                    .textInputAutocapitalization(.never)
#endif
                if BarcodeScannerAvailability.isSupported {
                    Button {
                        showingBarcodeScanner = true
                    } label: {
                        Label("Scan", systemImage: "barcode.viewfinder")
                            .labelStyle(.iconOnly)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    @ViewBuilder
    private var organizationSection: some View {
        Section("Organization") {
            locationPicker
            categoryPicker
            Stepper("Quantity: \(quantity)", value: $quantity, in: 1...9999)
            conditionPicker
        }
    }

    @ViewBuilder
    private var locationPicker: some View {
        Picker("Location", selection: $locationID) {
            Text("None").tag(PersistentIdentifier?.none)
            ForEach(locations) { loc in
                Text(loc.name).tag(Optional(loc.persistentModelID))
            }
        }
    }

    @ViewBuilder
    private var categoryPicker: some View {
        Picker("Category", selection: $categoryID) {
            Text("None").tag(PersistentIdentifier?.none)
            ForEach(categories) { cat in
                Label(cat.name, systemImage: cat.symbolName)
                    .tag(Optional(cat.persistentModelID))
            }
        }
    }

    @ViewBuilder
    private var conditionPicker: some View {
        Picker("Condition", selection: $condition) {
            ForEach(Condition.allCases) { c in
                Text(c.displayName).tag(c)
            }
        }
    }

    @ViewBuilder
    private var valueSection: some View {
        Section("Value") {
            priceField(title: "Purchase", value: $purchasePrice)
            priceField(title: "Replacement", value: $replacementPrice)
            TextField("Vendor / Store", text: $vendor)
            Toggle("Purchase date", isOn: $hasPurchaseDate)
            if hasPurchaseDate {
                DatePicker("Purchased", selection: $purchaseDate, displayedComponents: .date)
            }
            Toggle("Warranty expires", isOn: $hasWarranty)
            if hasWarranty {
                DatePicker("Expires", selection: $warrantyExpires, displayedComponents: .date)
            }
        }
    }

    @ViewBuilder
    private func priceField(title: String, value: Binding<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: value, format: .currency(code: currencyCode))
                .multilineTextAlignment(.trailing)
#if os(iOS)
                .keyboardType(.decimalPad)
#endif
        }
    }

    @ViewBuilder
    private var tagsSection: some View {
        Section("Tags") {
            TagInputView(
                tagNames: $tagNames,
                newTagText: $newTagText,
                suggestions: tagSuggestions
            )
        }
    }

    @ViewBuilder
    private var notesSection: some View {
        Section("Notes") {
            TextField("Notes", text: $notes, axis: .vertical)
                .lineLimit(3...8)
        }
    }

    private var tagSuggestions: [String] {
        let existing = Set(tagNames.map { $0.lowercased() })
        return allTags.map { $0.name }.filter { !existing.contains($0.lowercased()) }
    }

    @ViewBuilder
    private func photoRow(
        label: String,
        data: Binding<[Data]>,
        target: PhotoTarget
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(data.wrappedValue.enumerated()), id: \.offset) { index, bytes in
                        ZStack(alignment: .topTrailing) {
                            PhotoThumbnail(data: bytes, size: 80, cornerRadius: 8)
                            Button {
                                data.wrappedValue.remove(at: index)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(.white, .black.opacity(0.6))
                            }
                            .padding(2)
                        }
                    }
                    Button {
                        if CameraImagePickerAvailability.isSupported {
                            addPhotoTarget = target
                        } else {
                            presentLibrary(for: target)
                        }
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: "plus")
                            Text("Add").font(.caption)
                        }
                        .frame(width: 80, height: 80)
                        .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }
            if data.wrappedValue.isEmpty {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func presentLibrary(for target: PhotoTarget) {
        switch target {
        case .item: showingItemPicker = true
        case .receipt: showingReceiptPicker = true
        }
    }

    private func loadIfNeeded() {
        guard case .edit(let item) = mode else { return }
        name = item.name
        itemDescription = item.itemDescription
        modelNumber = item.modelNumber
        serialNumber = item.serialNumber
        quantity = item.quantity
        condition = item.condition
        purchasePrice = item.purchasePrice
        replacementPrice = item.replacementPrice
        currencyCode = item.currencyCode
        vendor = item.vendor
        notes = item.notes
        if let date = item.purchaseDate {
            hasPurchaseDate = true
            purchaseDate = date
        }
        if let date = item.warrantyExpires {
            hasWarranty = true
            warrantyExpires = date
        }
        locationID = item.location?.persistentModelID
        categoryID = item.category?.persistentModelID
        tagNames = (item.tags ?? []).map { $0.name }
        barcode = item.barcode
        itemPhotoData = item.itemPhotos.map { $0.imageData }
        receiptPhotoData = item.receiptPhotos.map { $0.imageData }
    }

    private func runReceiptOCR() {
        guard let data = receiptPhotoData.last else { return }
        isRunningOCR = true
        Task {
            let candidate = await ReceiptOCR.scan(data)
            await MainActor.run {
                isRunningOCR = false
                ocrCandidate = candidate
            }
        }
    }

    private func applyOCR(_ candidate: ReceiptCandidate) {
        if let v = candidate.vendor, !v.isEmpty { vendor = v }
        if let d = candidate.purchaseDate {
            hasPurchaseDate = true
            purchaseDate = d
        }
        if let p = candidate.totalPrice {
            purchasePrice = p
        }
    }

    private func importPhotos(_ items: [PhotosPickerItem], target: PhotoTarget) async {
        guard !items.isEmpty else { return }
        await MainActor.run { isImporting = true }
        defer { Task { @MainActor in isImporting = false } }
        var imported: [Data] = []
        for picker in items {
            do {
                if let raw = try await picker.loadTransferable(type: Data.self),
                   let normalized = ImageImporter.normalize(raw) {
                    imported.append(normalized)
                }
            } catch {
                await MainActor.run { importError = error.localizedDescription }
            }
        }
        await MainActor.run {
            switch target {
            case .item:
                itemPhotoData.append(contentsOf: imported)
                itemPickerItems.removeAll()
            case .receipt:
                receiptPhotoData.append(contentsOf: imported)
                receiptPickerItems.removeAll()
            }
        }
    }

    private enum PhotoTarget: Identifiable {
        case item, receipt
        var id: Self { self }
    }

    private func importCapturedPhoto(_ data: Data, target: PhotoTarget) async {
        await MainActor.run { isImporting = true }
        defer { Task { @MainActor in isImporting = false } }
        guard let normalized = ImageImporter.normalize(data) else {
            await MainActor.run { importError = "Couldn't process captured photo" }
            return
        }
        await MainActor.run {
            switch target {
            case .item: itemPhotoData.append(normalized)
            case .receipt: receiptPhotoData.append(normalized)
            }
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        let location = locationID.flatMap { id in locations.first(where: { $0.persistentModelID == id }) }
        let category = categoryID.flatMap { id in categories.first(where: { $0.persistentModelID == id }) }
        let resolvedTags = resolveTags(from: tagNames)

        let savedItem: Item
        switch mode {
        case .create:
            let item = Item(
                name: trimmedName,
                itemDescription: itemDescription,
                modelNumber: modelNumber,
                serialNumber: serialNumber,
                quantity: quantity,
                condition: condition,
                purchasePrice: purchasePrice,
                replacementPrice: replacementPrice,
                currencyCode: currencyCode,
                purchaseDate: hasPurchaseDate ? purchaseDate : nil,
                vendor: vendor,
                warrantyExpires: hasWarranty ? warrantyExpires : nil,
                notes: notes,
                barcode: barcode,
                location: location,
                category: category
            )
            modelContext.insert(item)
            item.tags = resolvedTags
            applyPhotos(to: item)
            savedItem = item
        case .edit(let item):
            item.name = trimmedName
            item.itemDescription = itemDescription
            item.modelNumber = modelNumber
            item.serialNumber = serialNumber
            item.quantity = quantity
            item.condition = condition
            item.purchasePrice = purchasePrice
            item.replacementPrice = replacementPrice
            item.currencyCode = currencyCode
            item.purchaseDate = hasPurchaseDate ? purchaseDate : nil
            item.vendor = vendor
            item.warrantyExpires = hasWarranty ? warrantyExpires : nil
            item.notes = notes
            item.barcode = barcode
            item.location = location
            item.category = category
            item.tags = resolvedTags
            item.updatedAt = Date()
            applyPhotos(to: item)
            savedItem = item
        }

        do {
            try modelContext.save()
            Task { await WarrantyNotifier.reschedule(for: savedItem) }
            dismiss()
        } catch {
            importError = "Couldn't save: \(error.localizedDescription)"
        }
    }

    private func resolveTags(from names: [String]) -> [Tag] {
        var result: [Tag] = []
        for raw in names {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let normalized = Tag.normalized(trimmed)
            if let existing = allTags.first(where: { Tag.normalized($0.name) == normalized }) {
                result.append(existing)
            } else {
                let tag = Tag(name: trimmed)
                modelContext.insert(tag)
                result.append(tag)
            }
        }
        return result
    }

    private func applyPhotos(to item: Item) {
        let existingItemPhotos = item.itemPhotos
        let existingReceiptPhotos = item.receiptPhotos

        for old in existingItemPhotos where !itemPhotoData.contains(old.imageData) {
            modelContext.delete(old)
        }
        for old in existingReceiptPhotos where !receiptPhotoData.contains(old.imageData) {
            modelContext.delete(old)
        }

        for (index, bytes) in itemPhotoData.enumerated() {
            if let match = existingItemPhotos.first(where: { $0.imageData == bytes }) {
                match.sortIndex = index
                continue
            }
            let photo = ItemPhoto(
                kind: .item,
                imageData: bytes,
                thumbnailData: ImageImporter.thumbnail(bytes),
                sortIndex: index
            )
            photo.item = item
            modelContext.insert(photo)
        }

        for (index, bytes) in receiptPhotoData.enumerated() {
            if let match = existingReceiptPhotos.first(where: { $0.imageData == bytes }) {
                match.sortIndex = index
                continue
            }
            let photo = ItemPhoto(
                kind: .receipt,
                imageData: bytes,
                thumbnailData: ImageImporter.thumbnail(bytes),
                sortIndex: index
            )
            photo.item = item
            modelContext.insert(photo)
        }
    }
}

struct TagInputView: View {
    @Binding var tagNames: [String]
    @Binding var newTagText: String
    let suggestions: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !tagNames.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(tagNames, id: \.self) { name in
                        HStack(spacing: 4) {
                            Text("#\(name)").font(.caption)
                            Button {
                                tagNames.removeAll { $0 == name }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.secondary.opacity(0.15), in: Capsule())
                    }
                }
            }
            HStack {
                TextField("Add tag and press return", text: $newTagText)
#if os(iOS)
                    .textInputAutocapitalization(.never)
#endif
                    .onSubmit(commit)
                Button("Add", action: commit)
                    .disabled(newTagText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            if !filteredSuggestions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(filteredSuggestions, id: \.self) { suggestion in
                            Button {
                                addUnique(suggestion)
                            } label: {
                                Text("#\(suggestion)")
                                    .font(.caption)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.secondary.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var filteredSuggestions: [String] {
        let query = newTagText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if query.isEmpty { return Array(suggestions.prefix(8)) }
        return suggestions.filter { $0.lowercased().contains(query) }.prefix(8).map { $0 }
    }

    private func commit() {
        let trimmed = newTagText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        addUnique(trimmed)
        newTagText = ""
    }

    private func addUnique(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let normalized = trimmed.lowercased()
        if !tagNames.contains(where: { $0.lowercased() == normalized }) {
            tagNames.append(trimmed)
        }
    }
}
