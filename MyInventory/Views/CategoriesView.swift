import SwiftUI
import SwiftData

private let availableSymbols: [String] = [
    "tag", "shippingbox", "tv", "desktopcomputer", "laptopcomputer",
    "iphone", "ipad", "headphones", "speaker.wave.2", "camera",
    "refrigerator", "washer", "stove", "fork.knife", "cup.and.saucer",
    "sofa", "bed.double", "chair", "lamp.desk", "books.vertical",
    "wrench.and.screwdriver", "hammer", "drill", "paintbrush", "paintpalette",
    "sparkles", "diamond", "watch.analog", "tshirt", "shoe",
    "figure.outdoor.cycle", "tennis.racket", "skis", "guitars", "music.note",
    "gamecontroller", "car", "bicycle", "binoculars", "briefcase",
    "doc", "folder", "key", "lock", "creditcard"
]

struct CategoriesView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: [SortDescriptor(\InventoryCategory.sortIndex)]) private var categories: [InventoryCategory]

    @State private var editing: InventoryCategory?
    @State private var showingAdd = false

    var body: some View {
        List {
            if categories.isEmpty {
                Text("No categories yet").foregroundStyle(.secondary)
            } else {
                ForEach(categories) { category in
                    HStack {
                        Image(systemName: category.symbolName)
                            .frame(width: 28)
                            .foregroundStyle(Color.accentColor)
                        Text(category.name)
                        Spacer()
                        Text("\(category.itemCount)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        editing = category
                    }
                }
                .onDelete(perform: delete)
                .onMove(perform: move)
            }
        }
        .navigationTitle("Categories")
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .environment(\.editMode, .constant(.active))
#endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingAdd = true
                } label: {
                    Label("Add", systemImage: "plus")
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .sheet(isPresented: $showingAdd) {
            NavigationStack {
                CategoryEditor(
                    title: "New Category",
                    initialName: "",
                    initialSymbol: "tag"
                ) { name, symbol in
                    let next = (categories.map { $0.sortIndex }.max() ?? -1) + 1
                    modelContext.insert(InventoryCategory(name: name, symbolName: symbol, sortIndex: next))
                }
            }
        }
        .sheet(item: $editing) { category in
            NavigationStack {
                CategoryEditor(
                    title: "Edit Category",
                    initialName: category.name,
                    initialSymbol: category.symbolName
                ) { name, symbol in
                    category.name = name
                    category.symbolName = symbol
                }
            }
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(categories[index])
        }
    }

    private func move(from source: IndexSet, to destination: Int) {
        var working = categories
        working.move(fromOffsets: source, toOffset: destination)
        for (index, category) in working.enumerated() {
            category.sortIndex = index
        }
    }
}

private struct CategoryEditor: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @State var name: String
    @State var symbol: String
    let onSave: (String, String) -> Void

    init(title: String, initialName: String, initialSymbol: String, onSave: @escaping (String, String) -> Void) {
        self.title = title
        self._name = State(initialValue: initialName)
        self._symbol = State(initialValue: initialSymbol)
        self.onSave = onSave
    }

    var body: some View {
        Form {
            Section("Name") {
                TextField("Category name", text: $name)
            }
            Section("Symbol") {
                HStack {
                    Image(systemName: symbol).font(.title2).frame(width: 32)
                    Text(symbol).font(.caption.monospaced()).foregroundStyle(.secondary)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                    ForEach(availableSymbols, id: \.self) { name in
                        Button {
                            symbol = name
                        } label: {
                            Image(systemName: name)
                                .font(.title3)
                                .frame(width: 36, height: 36)
                                .background(
                                    symbol == name ? Color.accentColor.opacity(0.25) : Color.secondary.opacity(0.1),
                                    in: RoundedRectangle(cornerRadius: 8)
                                )
                                .foregroundStyle(symbol == name ? Color.accentColor : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .navigationTitle(title)
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    onSave(trimmed, symbol)
                    dismiss()
                }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}
