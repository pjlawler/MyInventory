import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        InventoryListView()
            .task {
                SeedData.seedIfNeeded(context: modelContext)
                SeedData.deduplicate(context: modelContext)
            }
    }
}

#Preview {
    RootView()
        .modelContainer(for: [
            Item.self, ItemPhoto.self, InventoryLocation.self, InventoryCategory.self, Tag.self
        ], inMemory: true)
}
