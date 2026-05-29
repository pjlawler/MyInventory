import SwiftUI
import SwiftData

struct DocumentEditView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let document: MyDocument

    @State private var title: String = ""
    @State private var kind: DocumentKind = .other
    @State private var notes: String = ""

    var body: some View {
        Form {
            Section("Document") {
                TextField("Title", text: $title)
                Picker("Kind", selection: $kind) {
                    ForEach(DocumentKind.allCases) { kind in
                        Label(kind.displayName, systemImage: kind.symbolName).tag(kind)
                    }
                }
                TextField("Notes", text: $notes, axis: .vertical)
                    .lineLimit(3...8)
            }
            if let item = document.item {
                Section("Linked To") {
                    HStack(spacing: 10) {
                        Image(systemName: item.category?.symbolName ?? "shippingbox")
                            .foregroundStyle(.tint)
                        Text(item.name.isEmpty ? "Untitled Item" : item.name)
                        Spacer()
                    }
                }
            }
            Section("File") {
                LabeledContent("Format", value: document.isPDF ? "PDF" : "Image")
                LabeledContent(
                    "Added",
                    value: document.createdAt.formatted(date: .abbreviated, time: .shortened)
                )
            }
        }
        .navigationTitle("Edit Document")
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        title = document.title
        kind = document.kind
        notes = document.notes
    }

    private func save() {
        document.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        document.kind = kind
        document.notes = notes
        document.updatedAt = Date()
        try? modelContext.save()
        dismiss()
    }
}
