import SwiftUI
import SwiftData

struct LocationsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: [SortDescriptor(\InventoryLocation.sortIndex)]) private var locations: [InventoryLocation]

    @State private var newName: String = ""
    @State private var renaming: InventoryLocation?
    @State private var renameText: String = ""

    var body: some View {
        List {
            Section("Add Location") {
                HStack {
                    TextField("New location name", text: $newName)
                        .onSubmit(add)
                    Button("Add", action: add)
                        .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }

            Section("Your Locations") {
                if locations.isEmpty {
                    Text("No locations yet").foregroundStyle(.secondary)
                } else {
                    ForEach(locations) { location in
                        HStack {
                            Image(systemName: "mappin.and.ellipse")
                                .foregroundStyle(.secondary)
                            Text(location.name)
                            Spacer()
                            Text("\(location.itemCount)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            renameText = location.name
                            renaming = location
                        }
                    }
                    .onDelete(perform: delete)
                    .onMove(perform: move)
                }
            }
        }
        .navigationTitle("Locations")
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .environment(\.editMode, .constant(.active))
#endif
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .alert("Rename Location", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Name", text: $renameText)
            Button("Cancel", role: .cancel) { renaming = nil }
            Button("Save") {
                if let target = renaming {
                    let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty { target.name = trimmed }
                }
                renaming = nil
            }
        }
    }

    private func add() {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let next = (locations.map { $0.sortIndex }.max() ?? -1) + 1
        modelContext.insert(InventoryLocation(name: trimmed, sortIndex: next))
        newName = ""
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(locations[index])
        }
    }

    private func move(from source: IndexSet, to destination: Int) {
        var working = locations
        working.move(fromOffsets: source, toOffset: destination)
        for (index, location) in working.enumerated() {
            location.sortIndex = index
        }
    }
}
