import SwiftUI
import SwiftData

struct ItemDetailView: View {
    @Bindable var item: Item
    @Environment(\.modelContext) private var modelContext
    @State private var showingEdit = false
    @State private var fullScreenPhoto: ItemPhoto?
    @State private var isAppraising = false
    @State private var appraisalError: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if !item.itemPhotos.isEmpty {
                    photoStrip(item.itemPhotos)
                }

                summarySection
                pricingSection
                appraisalSection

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
                            Text("#\(tag.name)")
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.secondary.opacity(0.15), in: Capsule())
                        }
                    } header: {
                        sectionHeader("Tags", icon: "number")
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
        .alert(
            "Appraisal Error",
            isPresented: Binding(
                get: { appraisalError != nil },
                set: { if !$0 { appraisalError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { appraisalError = nil }
        } message: {
            Text(appraisalError ?? "")
        }
    }

    private var appraisalCurrency: String {
        item.appraisalCurrencyCode.isEmpty ? item.currencyCode : item.appraisalCurrencyCode
    }

    private var appraisalSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("AI Appraisal", icon: "sparkles")
                .padding(.bottom, 8)

            if item.hasAppraisal {
                HStack(spacing: 12) {
                    priceCard(title: "Est. Value", amount: item.appraisalEstimatedValue, code: appraisalCurrency)
                    priceCard(title: "Est. Replacement", amount: item.appraisalReplacementValue, code: appraisalCurrency)
                }
                if let date = item.appraisalDate {
                    Text("Appraised \(date.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.top, 6)
                }
                if !item.appraisalSummary.isEmpty {
                    Text(appraisalAttributed(item.appraisalSummary))
                        .font(.callout)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                }
            } else {
                Text("Estimate this item's current and replacement value using AI, grounded in current market data.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button {
                runAppraisal()
            } label: {
                HStack {
                    if isAppraising {
                        ProgressView()
                        Text("Appraising…")
                    } else {
                        Image(systemName: "sparkles")
                        Text(item.hasAppraisal ? "Re-appraise with AI" : "Appraise with AI")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(isAppraising)
            .padding(.top, 12)
        }
    }

    private func appraisalAttributed(_ string: String) -> AttributedString {
        (try? AttributedString(
            markdown: string,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(string)
    }

    private func runAppraisal() {
        isAppraising = true
        Task {
            do {
                let result = try await AppraisalService.appraise(item)
                await MainActor.run {
                    item.appraisalEstimatedValue = result.estimatedValue
                    item.appraisalReplacementValue = result.replacementValue
                    item.appraisalCurrencyCode = result.currency
                    item.appraisalSummary = result.summary
                    item.appraisalDate = Date()
                    item.updatedAt = Date()
                    try? modelContext.save()
                    isAppraising = false
                }
            } catch {
                await MainActor.run {
                    appraisalError = error.localizedDescription
                    isAppraising = false
                }
            }
        }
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
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Value", icon: "dollarsign.circle")
                .padding(.bottom, 8)
            HStack(spacing: 12) {
                priceCard(title: "Purchase", amount: item.purchasePrice, code: item.currencyCode)
                priceCard(title: "Replacement", amount: item.replacementPrice, code: item.currencyCode)
            }
        }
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

    private func priceCard(title: String, amount: Double, code: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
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
