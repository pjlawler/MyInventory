import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var lock = AppLockManager.shared

    var body: some View {
        ZStack {
            NavigationStack {
                DashboardView()
            }
            .task {
                SeedData.seedIfNeeded(context: modelContext)
                SeedData.deduplicate(context: modelContext)
            }

            if lock.isEnabled && lock.isLocked {
                LockScreenView(lock: lock)
                    .transition(.opacity)
            }
        }
        .task {
            if lock.isLocked { await lock.authenticate() }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                if lock.isLocked { Task { await lock.authenticate() } }
            case .background:
                lock.lockIfEnabled()
            default:
                break
            }
        }
    }
}

#Preview {
    RootView()
        .modelContainer(for: [
            Item.self, ItemPhoto.self, InventoryLocation.self, InventoryCategory.self, Tag.self
        ], inMemory: true)
}
