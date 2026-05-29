import Foundation
import SwiftData

enum SeedData {
    static let defaultsKey = "MyInventory.didSeedDefaults.v1"

    struct CategorySeed {
        let name: String
        let symbol: String
    }

    static let categories: [CategorySeed] = [
        .init(name: "Electronics", symbol: "tv"),
        .init(name: "Appliances", symbol: "refrigerator"),
        .init(name: "Furniture", symbol: "sofa"),
        .init(name: "Tools", symbol: "wrench.and.screwdriver"),
        .init(name: "Jewelry", symbol: "sparkles"),
        .init(name: "Clothing", symbol: "tshirt"),
        .init(name: "Books & Media", symbol: "books.vertical"),
        .init(name: "Sports & Outdoors", symbol: "figure.outdoor.cycle"),
        .init(name: "Kitchen", symbol: "fork.knife"),
        .init(name: "Art & Collectibles", symbol: "paintpalette"),
        .init(name: "Other", symbol: "shippingbox")
    ]

    static let locations: [String] = [
        "Living Room",
        "Kitchen",
        "Bedroom",
        "Office",
        "Garage",
        "Basement",
        "Storage"
    ]

    private static func key(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    @MainActor
    static func seedIfNeeded(context: ModelContext) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: defaultsKey) else { return }

        // Insert defaults by name so a partially-synced CloudKit store doesn't
        // get a second full copy of every category/location.
        let existingCategoryNames = Set(
            ((try? context.fetch(FetchDescriptor<InventoryCategory>())) ?? []).map { key($0.name) }
        )
        for (index, seed) in categories.enumerated() where !existingCategoryNames.contains(key(seed.name)) {
            context.insert(InventoryCategory(name: seed.name, symbolName: seed.symbol, sortIndex: index))
        }

        let existingLocationNames = Set(
            ((try? context.fetch(FetchDescriptor<InventoryLocation>())) ?? []).map { key($0.name) }
        )
        for (index, name) in locations.enumerated() where !existingLocationNames.contains(key(name)) {
            context.insert(InventoryLocation(name: name, sortIndex: index))
        }

        do {
            try context.save()
            defaults.set(true, forKey: defaultsKey)
        } catch {
            // If the save failed (e.g. CloudKit not ready yet), leave the flag
            // unset so we retry on next launch.
        }
    }

    /// Merges categories/locations that share a name (case-insensitive), keeping
    /// the earliest by sort order and reassigning any items off the duplicates.
    /// Needed because SwiftData + CloudKit can't enforce uniqueness, so a sync
    /// race can leave duplicate defaults across devices/reinstalls.
    @MainActor
    static func deduplicate(context: ModelContext) {
        var didChange = false

        if let allCategories = try? context.fetch(FetchDescriptor<InventoryCategory>(
            sortBy: [SortDescriptor(\.sortIndex), SortDescriptor(\.createdAt)]
        )) {
            var canonical: [String: InventoryCategory] = [:]
            for category in allCategories {
                let k = key(category.name)
                guard !k.isEmpty else { continue }
                if let keeper = canonical[k] {
                    for item in Array(category.items ?? []) {
                        item.category = keeper
                    }
                    context.delete(category)
                    didChange = true
                } else {
                    canonical[k] = category
                }
            }
        }

        if let allLocations = try? context.fetch(FetchDescriptor<InventoryLocation>(
            sortBy: [SortDescriptor(\.sortIndex), SortDescriptor(\.createdAt)]
        )) {
            var canonical: [String: InventoryLocation] = [:]
            for location in allLocations {
                let k = key(location.name)
                guard !k.isEmpty else { continue }
                if let keeper = canonical[k] {
                    for item in Array(location.items ?? []) {
                        item.location = keeper
                    }
                    context.delete(location)
                    didChange = true
                } else {
                    canonical[k] = location
                }
            }
        }

        if didChange {
            try? context.save()
        }
    }
}
