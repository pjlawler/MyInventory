import SwiftUI
import SwiftData

struct TagEditView: View {
    let tag: Tag?
    var initialName: String = ""
    let existingNames: [String]
    let onSaved: (Tag) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var name: String = ""
    @State private var color: TagColor = .blue

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var nameCollides: Bool {
        let lower = trimmedName.lowercased()
        return existingNames.contains { $0.lowercased() == lower && $0 != tag?.name }
    }

    private var canSave: Bool { !trimmedName.isEmpty && !nameCollides }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Tag name", text: $name)
#if os(iOS)
                        .textInputAutocapitalization(.words)
#endif
                    if nameCollides {
                        Text("A tag with that name already exists.")
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
                Section("Color") {
                    colorGrid.padding(.vertical, 4)
                }
                Section {
                    TagChipView(
                        name: trimmedName.isEmpty ? "Tag preview" : trimmedName,
                        color: color
                    )
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 4)
                } header: {
                    Text("Preview")
                }
            }
            .navigationTitle(tag == nil ? "New Tag" : "Edit Tag")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!canSave)
                }
            }
            .onAppear {
                if let tag {
                    name = tag.name
                    color = tag.color
                } else {
                    name = initialName
                }
            }
        }
    }

    private var colorGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)
        return LazyVGrid(columns: columns, spacing: 12) {
            ForEach(TagColor.allCases, id: \.self) { swatch in
                Button { color = swatch } label: {
                    Circle()
                        .fill(swatch.swiftUIColor)
                        .frame(width: 32, height: 32)
                        .overlay(
                            Circle().strokeBorder(
                                color == swatch ? Color.primary : Color.clear,
                                lineWidth: 3
                            )
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(swatch.rawValue))
            }
        }
    }

    private func save() {
        guard canSave else { return }
        if let tag {
            tag.name = trimmedName
            tag.color = color
            try? modelContext.save()
            onSaved(tag)
        } else {
            let newTag = Tag(name: trimmedName, color: color)
            modelContext.insert(newTag)
            try? modelContext.save()
            onSaved(newTag)
        }
        dismiss()
    }
}
