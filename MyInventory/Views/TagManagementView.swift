import SwiftUI
import SwiftData

struct TagManagementView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Tag.name) private var allTags: [Tag]

    @State private var editingTag: Tag?
    @State private var creatingTag = false
    @State private var pendingDelete: Tag?
    @State private var showingDeleteConfirm = false

    var body: some View {
        List {
            if allTags.isEmpty {
                ContentUnavailableView(
                    "No tags yet",
                    systemImage: "tag",
                    description: Text("Tap + to create your first tag.")
                )
                .listRowBackground(Color.clear)
            } else {
                ForEach(allTags) { tag in
                    Button {
                        editingTag = tag
                    } label: {
                        HStack {
                            TagChipView(name: tag.name, color: tag.color)
                            Spacer()
                            Text("\(tag.itemCount)")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            if tag.itemCount == 0 {
                                delete(tag)
                            } else {
                                pendingDelete = tag
                                showingDeleteConfirm = true
                            }
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .navigationTitle("Manage Tags")
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    creatingTag = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("New tag")
            }
        }
        .sheet(item: $editingTag) { tag in
            TagEditView(
                tag: tag,
                existingNames: allTags.map(\.name)
            ) { _ in }
        }
        .sheet(isPresented: $creatingTag) {
            TagEditView(
                tag: nil,
                existingNames: allTags.map(\.name)
            ) { _ in }
        }
        .confirmationDialog(
            confirmTitle,
            isPresented: $showingDeleteConfirm,
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { tag in
            Button("Delete Tag", role: .destructive) { delete(tag) }
            Button("Cancel", role: .cancel) { }
        } message: { tag in
            Text("\"\(tag.name)\" is on \(tag.itemCount) item\(tag.itemCount == 1 ? "" : "s"). Deleting it removes it from those items. The items themselves won't be deleted.")
        }
    }

    private var confirmTitle: String {
        guard let tag = pendingDelete else { return "Delete tag?" }
        return "Delete \"\(tag.name)\"?"
    }

    private func delete(_ tag: Tag) {
        for item in (tag.items ?? []) {
            item.tags = (item.tags ?? []).filter { $0.persistentModelID != tag.persistentModelID }
        }
        modelContext.delete(tag)
        try? modelContext.save()
    }
}
