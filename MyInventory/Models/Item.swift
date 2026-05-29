import Foundation
import SwiftData

@Model
final class Item {
    var name: String = ""
    var itemDescription: String = ""
    var modelNumber: String = ""
    var serialNumber: String = ""
    var quantity: Int = 1
    var conditionRaw: String = Condition.excellent.rawValue
    var purchasePrice: Double = 0
    var replacementPrice: Double = 0
    var currentValue: Double = 0
    var currencyCode: String = "USD"
    var purchaseDate: Date? = nil
    var vendor: String = ""
    var warrantyExpires: Date? = nil
    var notes: String = ""
    var barcode: String = ""
    var notificationID: UUID = UUID()
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    var appraisalSummary: String = ""
    var appraisalEstimatedValue: Double = 0
    var appraisalReplacementValue: Double = 0
    var appraisalCurrencyCode: String = ""
    var appraisalDate: Date? = nil

    @Relationship(deleteRule: .cascade, inverse: \ItemPhoto.item)
    var photos: [ItemPhoto]? = []

    @Relationship(deleteRule: .cascade, inverse: \MyDocument.item)
    var documents: [MyDocument]? = []

    var location: InventoryLocation?
    var category: InventoryCategory?

    @Relationship(inverse: \Tag.items)
    var tags: [Tag]? = []

    init(
        name: String = "",
        itemDescription: String = "",
        modelNumber: String = "",
        serialNumber: String = "",
        quantity: Int = 1,
        condition: Condition = .excellent,
        purchasePrice: Double = 0,
        replacementPrice: Double = 0,
        currencyCode: String = "USD",
        purchaseDate: Date? = nil,
        vendor: String = "",
        warrantyExpires: Date? = nil,
        notes: String = "",
        barcode: String = "",
        location: InventoryLocation? = nil,
        category: InventoryCategory? = nil
    ) {
        self.name = name
        self.itemDescription = itemDescription
        self.modelNumber = modelNumber
        self.serialNumber = serialNumber
        self.quantity = quantity
        self.conditionRaw = condition.rawValue
        self.purchasePrice = purchasePrice
        self.replacementPrice = replacementPrice
        self.currencyCode = currencyCode
        self.purchaseDate = purchaseDate
        self.vendor = vendor
        self.warrantyExpires = warrantyExpires
        self.notes = notes
        self.barcode = barcode
        self.location = location
        self.category = category
        self.notificationID = UUID()
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    var condition: Condition {
        get { Condition(rawValue: conditionRaw) ?? .excellent }
        set { conditionRaw = newValue.rawValue }
    }

    var itemPhotos: [ItemPhoto] {
        (photos ?? [])
            .filter { $0.kind == .item }
            .sorted { $0.sortIndex < $1.sortIndex }
    }

    var receiptPhotos: [ItemPhoto] {
        (photos ?? [])
            .filter { $0.kind == .receipt }
            .sorted { $0.sortIndex < $1.sortIndex }
    }

    var heroPhoto: ItemPhoto? { itemPhotos.first }

    var tagList: [Tag] {
        (tags ?? []).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var hasAppraisal: Bool { appraisalDate != nil }

    var certificateDocument: MyDocument? {
        (documents ?? []).first { $0.kind == .certificate }
    }

    var warrantyDocument: MyDocument? {
        (documents ?? []).first { $0.kind == .warranty }
    }
}
