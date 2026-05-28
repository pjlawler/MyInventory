import SwiftUI
import SwiftData

enum ItemSortOption: String, CaseIterable, Identifiable {
    case nameAZ
    case nameZA
    case recentlyAdded
    case recentlyUpdated
    case purchasePriceHighLow
    case purchasePriceLowHigh

    var id: String { rawValue }

    var label: String {
        switch self {
        case .nameAZ: return "Name (A→Z)"
        case .nameZA: return "Name (Z→A)"
        case .recentlyAdded: return "Recently Added"
        case .recentlyUpdated: return "Recently Updated"
        case .purchasePriceHighLow: return "Price (High→Low)"
        case .purchasePriceLowHigh: return "Price (Low→High)"
        }
    }
}

struct InventoryListView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: [SortDescriptor(\Item.name)]) private var items: [Item]
    @Query(sort: [SortDescriptor(\InventoryLocation.sortIndex)]) private var locations: [InventoryLocation]
    @Query(sort: [SortDescriptor(\InventoryCategory.sortIndex)]) private var categories: [InventoryCategory]
    @Query(sort: [SortDescriptor(\Tag.name)]) private var tags: [Tag]

    @State private var searchText: String = ""
    @State private var selectedLocation: InventoryLocation?
    @State private var selectedCategory: InventoryCategory?
    @State private var selectedTag: Tag?
    @State private var sort: ItemSortOption = .nameAZ

    @State private var showingAddItem = false
    @State private var showingLocations = false
    @State private var showingCategories = false
    @State private var showingReports = false
    @State private var showingSettings = false

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Inventory")
                .searchable(text: $searchText, prompt: "Search name, model, serial, notes, tags")
                .toolbar { toolbarContent }
                .sheet(isPresented: $showingAddItem) {
                    NavigationStack {
                        ItemEditView(mode: .create)
                    }
                }
                .sheet(isPresented: $showingLocations) {
                    NavigationStack {
                        LocationsView()
                    }
                }
                .sheet(isPresented: $showingCategories) {
                    NavigationStack {
                        CategoriesView()
                    }
                }
                .sheet(isPresented: $showingReports) {
                    NavigationStack {
                        ReportsView(
                            availableItems: filteredItems,
                            filterDescription: filterDescription,
                            currencyCode: dominantCurrencyCode
                        )
                    }
                }
                .sheet(isPresented: $showingSettings) {
                    NavigationStack {
                        SettingsView()
                    }
                }
        }
    }

    private var filterDescription: String {
        var parts: [String] = []
        if let selectedLocation { parts.append("Location: \(selectedLocation.name)") }
        if let selectedCategory { parts.append("Category: \(selectedCategory.name)") }
        if let selectedTag { parts.append("Tag: #\(selectedTag.name)") }
        let trimmedSearch = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedSearch.isEmpty { parts.append("Search: \"\(trimmedSearch)\"") }
        return parts.isEmpty ? "All Items" : parts.joined(separator: " · ")
    }

    private var dominantCurrencyCode: String {
        let counts = Dictionary(grouping: filteredItems, by: { $0.currencyCode })
            .mapValues { $0.count }
        return counts.max(by: { $0.value < $1.value })?.key ?? (Locale.current.currency?.identifier ?? "USD")
    }

    @ViewBuilder
    private var content: some View {
        if items.isEmpty {
            emptyState
        } else {
            VStack(spacing: 0) {
                filterBar
                listBody
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No items yet", systemImage: "shippingbox")
        } description: {
            Text("Tap + to add your first inventory item.")
        } actions: {
            Button {
                showingAddItem = true
            } label: {
                Label("Add Item", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterMenu(
                    title: selectedLocation?.name ?? "Location",
                    isActive: selectedLocation != nil,
                    systemImage: "mappin.and.ellipse"
                ) {
                    Button("All Locations") { selectedLocation = nil }
                    Divider()
                    ForEach(locations) { loc in
                        Button(loc.name) { selectedLocation = loc }
                    }
                }

                FilterMenu(
                    title: selectedCategory?.name ?? "Category",
                    isActive: selectedCategory != nil,
                    systemImage: selectedCategory?.symbolName ?? "tag"
                ) {
                    Button("All Categories") { selectedCategory = nil }
                    Divider()
                    ForEach(categories) { cat in
                        Button {
                            selectedCategory = cat
                        } label: {
                            Label(cat.name, systemImage: cat.symbolName)
                        }
                    }
                }

                if !tags.isEmpty {
                    FilterMenu(
                        title: selectedTag?.name ?? "Tag",
                        isActive: selectedTag != nil,
                        systemImage: "number"
                    ) {
                        Button("All Tags") { selectedTag = nil }
                        Divider()
                        ForEach(tags) { tag in
                            Button(tag.name) { selectedTag = tag }
                        }
                    }
                }

                if selectedLocation != nil || selectedCategory != nil || selectedTag != nil {
                    Button {
                        selectedLocation = nil
                        selectedCategory = nil
                        selectedTag = nil
                    } label: {
                        Label("Clear", systemImage: "xmark.circle.fill")
                            .labelStyle(.titleAndIcon)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
        .background(.bar)
    }

    private var filteredItems: [Item] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = items.filter { item in
            if let selectedLocation, item.location?.persistentModelID != selectedLocation.persistentModelID {
                return false
            }
            if let selectedCategory, item.category?.persistentModelID != selectedCategory.persistentModelID {
                return false
            }
            if let selectedTag {
                let hasTag = (item.tags ?? []).contains { $0.persistentModelID == selectedTag.persistentModelID }
                if !hasTag { return false }
            }
            if !query.isEmpty {
                if !matches(item: item, query: query) { return false }
            }
            return true
        }
        return sortedItems(filtered)
    }

    private func matches(item: Item, query: String) -> Bool {
        if item.name.lowercased().contains(query) { return true }
        if item.modelNumber.lowercased().contains(query) { return true }
        if item.serialNumber.lowercased().contains(query) { return true }
        if item.itemDescription.lowercased().contains(query) { return true }
        if item.notes.lowercased().contains(query) { return true }
        if item.vendor.lowercased().contains(query) { return true }
        if (item.tags ?? []).contains(where: { $0.name.lowercased().contains(query) }) { return true }
        return false
    }

    private func sortedItems(_ list: [Item]) -> [Item] {
        switch sort {
        case .nameAZ:
            return list.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case .nameZA:
            return list.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedDescending }
        case .recentlyAdded:
            return list.sorted { $0.createdAt > $1.createdAt }
        case .recentlyUpdated:
            return list.sorted { $0.updatedAt > $1.updatedAt }
        case .purchasePriceHighLow:
            return list.sorted { $0.purchasePrice > $1.purchasePrice }
        case .purchasePriceLowHigh:
            return list.sorted { $0.purchasePrice < $1.purchasePrice }
        }
    }

    private var listBody: some View {
        let results = filteredItems
        return Group {
            if results.isEmpty {
                ContentUnavailableView.search
            } else {
                List {
                    ForEach(results) { item in
                        NavigationLink {
                            ItemDetailView(item: item)
                        } label: {
                            InventoryRow(item: item)
                        }
                    }
                    .onDelete { offsets in
                        let toDelete = offsets.map { results[$0] }
                        let notificationIDs = toDelete.map(\.notificationID)
                        for item in toDelete {
                            modelContext.delete(item)
                        }
                        Task {
                            for id in notificationIDs {
                                await WarrantyNotifier.cancel(notificationID: id)
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
#if os(iOS)
        ToolbarItem(placement: .topBarLeading) {
            Menu {
                Button {
                    showingReports = true
                } label: {
                    Label("Export PDF…", systemImage: "doc.richtext")
                }
                Divider()
                Button {
                    showingLocations = true
                } label: {
                    Label("Locations", systemImage: "mappin.and.ellipse")
                }
                Button {
                    showingCategories = true
                } label: {
                    Label("Categories", systemImage: "tag")
                }
                Button {
                    showingSettings = true
                } label: {
                    Label("Settings", systemImage: "gear")
                }
                Divider()
                Picker("Sort", selection: $sort) {
                    ForEach(ItemSortOption.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
            } label: {
                Image(systemName: "line.3.horizontal.decrease.circle")
            }
        }

        ToolbarItem(placement: .topBarTrailing) {
            Button {
                showingAddItem = true
            } label: {
                Label("Add", systemImage: "plus")
            }
        }
#else
        ToolbarItem {
            Menu {
                Button("Export PDF…") { showingReports = true }
                Divider()
                Button("Manage Locations") { showingLocations = true }
                Button("Manage Categories") { showingCategories = true }
                Button("Settings…") { showingSettings = true }
                Divider()
                Picker("Sort", selection: $sort) {
                    ForEach(ItemSortOption.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
            } label: {
                Label("Options", systemImage: "ellipsis.circle")
            }
        }
        ToolbarItem {
            Button {
                showingAddItem = true
            } label: {
                Label("Add Item", systemImage: "plus")
            }
        }
#endif
    }
}

private struct InventoryRow: View {
    let item: Item

    var body: some View {
        HStack(spacing: 12) {
            CategoryIconThumbnail(symbolName: item.category?.symbolName ?? "shippingbox")
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name.isEmpty ? "Untitled Item" : item.name)
                    .font(.headline)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    if let category = item.category {
                        Label(category.name, systemImage: category.symbolName)
                            .labelStyle(.titleAndIcon)
                    }
                    if let location = item.location {
                        if item.category != nil { Text("·").foregroundStyle(.tertiary) }
                        Label(location.name, systemImage: "mappin.and.ellipse")
                            .labelStyle(.titleAndIcon)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            Spacer()
            if item.quantity > 1 {
                Text("×\(item.quantity)")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.15), in: Capsule())
            }
        }
        .padding(.vertical, 4)
    }
}

private struct CategoryIconThumbnail: View {
    let symbolName: String
    var size: CGFloat = 56
    var cornerRadius: CGFloat = 8

    var body: some View {
        ZStack {
            Color.accentColor.opacity(0.15)
            Image(systemName: symbolName)
                .font(.title2)
                .foregroundStyle(Color.accentColor)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

private struct FilterMenu<MenuContent: View>: View {
    let title: String
    let isActive: Bool
    let systemImage: String
    @ViewBuilder var content: () -> MenuContent

    var body: some View {
        Menu {
            content()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                Text(title)
                Image(systemName: "chevron.down")
                    .font(.caption2)
            }
            .font(.subheadline)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule().fill(isActive ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.12))
            )
            .foregroundStyle(isActive ? Color.accentColor : Color.primary)
        }
    }
}
