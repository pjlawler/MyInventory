import SwiftUI

struct ReportsView: View {
    @Environment(\.dismiss) private var dismiss

    let availableItems: [Item]
    let filterDescription: String
    let currencyCode: String

    @State private var reportType: ReportType = .fullInventory
    @State private var title: String = ReportType.fullInventory.defaultTitle
    @State private var owner: String = ""
    @State private var generatedReport: GeneratedReport?
    @State private var isBuilding: Bool = false
    @State private var errorText: String?

    var body: some View {
        Form {
            Section("Report Type") {
                Picker("Type", selection: $reportType) {
                    ForEach(ReportType.allCases) { type in
                        Text(type.displayName).tag(type)
                    }
                }
                .pickerStyle(.segmented)
                Text(reportType.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Details") {
                TextField("Report title", text: $title)
                TextField("Prepared for (optional)", text: $owner)
            }

            Section("Scope") {
                LabeledContent("Filter") {
                    Text(filterDescription)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                }
                LabeledContent("Items") {
                    Text("\(availableItems.count)")
                        .foregroundStyle(.secondary)
                }
            }

            if availableItems.isEmpty {
                Text("No items match the current filter. Adjust the filter on the previous screen and try again.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Export PDF Report")
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Generate") { build() }
                    .disabled(availableItems.isEmpty || isBuilding)
            }
        }
        .onChange(of: reportType) { _, newValue in
            if title.isEmpty || ReportType.allCases.contains(where: { $0.defaultTitle == title }) {
                title = newValue.defaultTitle
            }
        }
        .overlay {
            if isBuilding {
                ProgressView("Building PDF…")
                    .padding(20)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .alert("Couldn't generate report", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button("OK", role: .cancel) { errorText = nil }
        } message: {
            Text(errorText ?? "")
        }
        .sheet(item: $generatedReport) { report in
            GeneratedReportShareView(url: report.url) {
                generatedReport = nil
                dismiss()
            }
        }
    }

    private func build() {
        isBuilding = true
        let config = ReportConfig(
            type: reportType,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? reportType.defaultTitle : title,
            owner: owner.trimmingCharacters(in: .whitespacesAndNewlines),
            filterDescription: filterDescription,
            items: availableItems,
            currencyCode: currencyCode
        )
        Task { @MainActor in
            defer { isBuilding = false }
            do {
                let url = try PDFReportBuilder.build(config: config)
                generatedReport = GeneratedReport(url: url)
            } catch {
                errorText = describe(error)
            }
        }
    }

    private func describe(_ error: Error) -> String {
        if let err = error as? PDFReportBuilder.BuildError {
            switch err {
            case .couldNotCreatePDFContext: return "Could not create PDF file."
            case .noItems: return "There are no items to include."
            }
        }
        return error.localizedDescription
    }
}

private struct GeneratedReportShareView: View {
    let url: URL
    let onDone: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "doc.richtext.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(Color.accentColor)
                Text("Report Ready")
                    .font(.title2.weight(.semibold))
                Text(url.lastPathComponent)
                    .font(.callout.monospaced())
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                ShareLink(item: url) {
                    Label("Share / Save…", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.horizontal, 32)

                Button("Done") {
                    dismiss()
                    onDone()
                }
                .padding(.top, 4)

                Spacer()
            }
            .padding(.top, 32)
            .navigationTitle("Export")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
        }
    }
}

private struct GeneratedReport: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}
