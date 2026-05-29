import Foundation

enum CloudKitConfig {
    /// The iCloud container identifier declared in entitlements.
    /// Must match `com.apple.developer.icloud-container-identifiers` in MyInventory.entitlements
    /// and the container provisioned for the team in the Apple Developer portal.
    static let containerIdentifier = "iCloud.com.lawlerinnovationsinc.MyInventory"
}
