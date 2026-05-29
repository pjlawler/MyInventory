import Foundation
import UserNotifications

@MainActor
enum WarrantyNotifier {
    enum AuthorizationState {
        case notDetermined
        case denied
        case authorized
    }

    static func authorizationState() async -> AuthorizationState {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined: return .notDetermined
        case .denied: return .denied
        default: return .authorized
        }
    }

    /// Requests permission if it hasn't been asked yet. Returns whether reminders may be scheduled.
    @discardableResult
    static func requestAuthorizationIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            do {
                return try await center.requestAuthorization(options: [.alert, .sound, .badge])
            } catch {
                return false
            }
        case .denied:
            return false
        default:
            return true
        }
    }

    static func reschedule(for item: Item) async {
        await cancel(notificationID: item.notificationID, name: item.name)

        let prefs = NotificationPreferences.shared
        guard prefs.warrantyRemindersEnabled,
              let expires = item.warrantyExpires else { return }

        let granted = await requestAuthorizationIfNeeded()
        guard granted else { return }

        let center = UNUserNotificationCenter.current()
        let calendar = Calendar.current
        let now = Date()

        for days in prefs.activeWarrantyOffsets {
            guard let triggerDate = calendar.date(byAdding: .day, value: -days, to: expires) else { continue }
            var components = calendar.dateComponents([.year, .month, .day], from: triggerDate)
            components.hour = 9
            components.minute = 0
            guard let fireDate = calendar.date(from: components), fireDate > now else { continue }

            let content = UNMutableNotificationContent()
            content.title = "Warranty expiring soon"
            let label = item.name.isEmpty ? "An item" : item.name
            let suffix = days == 1 ? "tomorrow" : "in \(days) days"
            content.body = "\(label)'s warranty expires \(suffix) (\(expires.formatted(date: .abbreviated, time: .omitted)))."
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: identifier(itemID: item.notificationID, days: days),
                content: content,
                trigger: trigger
            )
            do {
                try await center.add(request)
            } catch {
                // best-effort scheduling; skip silently on failure
            }
        }
    }

    static func cancel(notificationID: UUID, name: String? = nil) async {
        let center = UNUserNotificationCenter.current()
        let prefix = "warranty.\(notificationID.uuidString)"
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
        if !ids.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    /// Force-cancel and re-schedule all items (used when preferences change).
    static func rescheduleAll(items: [Item]) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let allWarrantyIDs = pending.map(\.identifier).filter { $0.hasPrefix("warranty.") }
        center.removePendingNotificationRequests(withIdentifiers: allWarrantyIDs)
        for item in items {
            await reschedule(for: item)
        }
    }

    private static func identifier(itemID: UUID, days: Int) -> String {
        "warranty.\(itemID.uuidString).\(days)"
    }
}
