import Foundation
import Observation

@Observable
final class NotificationPreferences {
    static let shared = NotificationPreferences()

    static let availableOffsets: [Int] = [30, 14, 7, 1]
    static let defaultOffsets: Set<Int> = [30, 14, 7]

    var warrantyRemindersEnabled: Bool {
        didSet { defaults.set(warrantyRemindersEnabled, forKey: enabledKey) }
    }

    var warrantyOffsetDays: Set<Int> {
        didSet { defaults.set(Array(warrantyOffsetDays).sorted(), forKey: offsetsKey) }
    }

    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private let enabledKey = "notif.warranty.enabled"
    @ObservationIgnored private let offsetsKey = "notif.warranty.offsets"

    private init() {
        if defaults.object(forKey: enabledKey) != nil {
            self.warrantyRemindersEnabled = defaults.bool(forKey: enabledKey)
        } else {
            self.warrantyRemindersEnabled = true
        }
        if let stored = defaults.array(forKey: offsetsKey) as? [Int], !stored.isEmpty {
            self.warrantyOffsetDays = Set(stored)
        } else {
            self.warrantyOffsetDays = NotificationPreferences.defaultOffsets
        }
    }

    var activeWarrantyOffsets: [Int] {
        warrantyOffsetDays.sorted(by: >)
    }
}
