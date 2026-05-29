//
//  MyInventoryApp.swift
//  MyInventory
//
//  Created by Patrick Lawler on 5/27/26.
//

import SwiftUI
import SwiftData

@main
struct MyInventoryApp: App {
    let sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Item.self,
            ItemPhoto.self,
            InventoryLocation.self,
            InventoryCategory.self,
            Tag.self,
            MyDocument.self
        ])

        let privateConfig = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .private(CloudKitConfig.containerIdentifier)
        )

        do {
            return try ModelContainer(for: schema, configurations: privateConfig)
        } catch {
            // Fall back to a local-only container if CloudKit can't initialize
            // (e.g. running on a simulator without iCloud signed in).
            let localConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            do {
                return try ModelContainer(for: schema, configurations: [localConfig])
            } catch {
                fatalError("Could not create ModelContainer: \(error)")
            }
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .modelContainer(sharedModelContainer)
        }
    }
}
