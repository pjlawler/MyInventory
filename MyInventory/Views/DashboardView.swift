import SwiftUI
import SwiftData

struct DashboardView: View {
    @Query private var items: [Item]
    @Query private var documents: [MyDocument]
    @State private var showingSettings = false

    var body: some View {
        List {
            NavigationLink {
                InventoryListView()
            } label: {
                HStack {
                    Label("Total Items", systemImage: "shippingbox.fill")
                    Spacer()
                    Text("\(totalItemCount)")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            NavigationLink {
                DocumentsListView()
            } label: {
                HStack {
                    Label("My Documents", systemImage: "folder.fill")
                    Spacer()
                    Text("\(documents.count)")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
        .navigationTitle("Possession Tracker")
#if os(iOS)
        .navigationBarTitleDisplayMode(.large)
#endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingSettings = true
                } label: {
                    Label("Settings", systemImage: "gear")
                }
            }
        }
        .sheet(isPresented: $showingSettings) {
            NavigationStack {
                SettingsView()
            }
        }
    }

    private var totalItemCount: Int {
        items.reduce(0) { $0 + max(1, $1.quantity) }
    }
}
