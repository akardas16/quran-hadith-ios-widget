import Foundation
import UserNotifications

/// Schedules a local notification at each upcoming 4-hour boundary, carrying the
/// exact verse/hadith that the widget will show for that window.
///
/// Because content selection is deterministic (see `ContentStore`), the app can
/// pre-compute future items and schedule them ahead of time. iOS keeps at most
/// 64 pending local notifications, so we schedule a rolling window and refresh it
/// every time the app becomes active.
enum NotificationScheduler {

    /// How many future windows to schedule (kept under iOS's 64-notification cap).
    private static let scheduleCount = 60
    private static let identifierPrefix = "ayethadis-"

    /// Ask for permission once, then schedule. Safe to call on every launch.
    static func requestAuthorizationAndSchedule() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
                    if granted { scheduleUpcoming() }
                }
            case .authorized, .provisional, .ephemeral:
                scheduleUpcoming()
            default:
                break // denied — nothing to do
            }
        }
    }

    /// Replace the pending queue with notifications for the next `scheduleCount`
    /// 4-hour windows (future boundaries only).
    static func scheduleUpcoming() {
        guard let store = ContentStore.shared else { return }
        let center = UNUserNotificationCenter.current()

        // Clear only our own requests, then re-add the fresh window.
        center.getPendingNotificationRequests { pending in
            let ours = pending
                .map(\.identifier)
                .filter { $0.hasPrefix(identifierPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: ours)

            let now = Date()
            // windows + 1 because entry 0 is the current (already-started) window.
            for (date, item) in store.upcomingEntries(windows: scheduleCount + 1) where date > now {
                let content = UNMutableNotificationContent()
                content.title = item.kind.title
                content.subtitle = item.reference
                content.body = snippet(item.text)
                content.sound = .default

                let comps = Calendar.current.dateComponents(
                    [.year, .month, .day, .hour, .minute, .second], from: date)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "\(identifierPrefix)\(Int(date.timeIntervalSince1970))",
                    content: content,
                    trigger: trigger)
                center.add(request)
            }
        }
    }

    /// Notifications show only a few lines; cap long hadiths to keep them readable.
    private static func snippet(_ text: String, limit: Int = 240) -> String {
        guard text.count > limit else { return text }
        let end = text.index(text.startIndex, offsetBy: limit)
        return text[..<end].trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}
