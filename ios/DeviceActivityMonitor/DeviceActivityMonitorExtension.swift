import DeviceActivity
import Foundation
import UserNotifications

// T007-T008: DeviceActivityMonitor extension - when user opens blocked app, schedule content notification
// Reads blocked bundle IDs and scheduled content from App Group; uses UNUserNotificationCenter (extension runs in separate process)
class DeviceActivityMonitorExtension: DeviceActivityMonitor {

    private static let APP_GROUP_ID = "group.com.ahmed.hisn"
    private static let KEY_STATS_EVENTS_QUEUE = "stats_events_queue"
    private static let CONTENT_REMINDER_CATEGORY_ID = "HESN_CONTENT_REMINDER"
    private static let KEY_LAST_CONTENT_SURFACE_SHOWN_TIME = "last_content_surface_shown_time"

    private func getUserDefaults() -> UserDefaults? {
        UserDefaults(suiteName: Self.APP_GROUP_ID)
    }

    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        print("[DeviceActivityMonitor] Threshold reached. event=\(event.rawValue) activity=\(activity.rawValue)")
        // User used a blocked app for threshold duration (e.g. 1 sec) - schedule content notification
        scheduleContentNotificationFromAppGroup()
    }

    private func scheduleContentNotificationFromAppGroup() {
        guard let defaults = getUserDefaults() else { return }
        guard let title = defaults.string(forKey: "content_notification_title"),
              let body = defaults.string(forKey: "content_notification_body"),
              let intervalMinutes = defaults.object(forKey: "content_notification_interval_minutes") as? Int,
              intervalMinutes > 0 else { return }  // T008: No notification when content notifications off
        print("[DeviceActivityMonitor] Scheduling from AppGroup with interval=\(intervalMinutes)m")

        let sanitizedTitle = title.replacingOccurrences(of: "(", with: "").replacingOccurrences(of: ")", with: "")
        let sanitizedBody = body.replacingOccurrences(of: "(", with: "").replacingOccurrences(of: ")", with: "")
        let lastDismissTime = Int64(defaults.integer(forKey: "content_notification_last_dismiss_time"))
        _ = lastDismissTime

        var userInfo: [String: Any] = ["type": "content_reminder"]
        if let data = defaults.data(forKey: "content_notification_userinfo"),
           let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            userInfo = parsed
        }

        enqueueStatsEvent(defaults: defaults, type: "notification_shown", userInfo: userInfo)

        // T007: Show content notification 1-5s after user opened blocked app (1s meets ≤5s requirement)
        let delaySeconds = 1

        let content = UNMutableNotificationContent()
        content.title = sanitizedTitle
        content.body = sanitizedBody
        content.sound = .default
        content.userInfo = userInfo
        content.categoryIdentifier = Self.CONTENT_REMINDER_CATEGORY_ID
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(delaySeconds), repeats: false)
        let request = UNNotificationRequest(identifier: "hesn_blocked_app_reminder", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                print("[DeviceActivityMonitor] Failed to add immediate reminder: \(error.localizedDescription)")
            } else {
                print("[DeviceActivityMonitor] Added immediate reminder request")
            }
            defaults.set(Int(Date().timeIntervalSince1970 * 1000), forKey: Self.KEY_LAST_CONTENT_SURFACE_SHOWN_TIME)
        }

        // T013: If show during usage enabled, schedule interval notification while in blocked app
        let showDuringUsage = defaults.bool(forKey: "show_during_usage")
        if showDuringUsage && intervalMinutes > 0 {
            let intervalSeconds = TimeInterval(intervalMinutes * 60)
            let intervalTrigger = UNTimeIntervalNotificationTrigger(timeInterval: intervalSeconds, repeats: false)
            let intervalRequest = UNNotificationRequest(identifier: "hesn_blocked_app_during_usage", content: content, trigger: intervalTrigger)
            UNUserNotificationCenter.current().add(intervalRequest) { error in
                if let error {
                    print("[DeviceActivityMonitor] Failed to add during-usage reminder: \(error.localizedDescription)")
                } else {
                    print("[DeviceActivityMonitor] Added during-usage reminder request")
                }
                defaults.set(Int(Date().timeIntervalSince1970 * 1000), forKey: Self.KEY_LAST_CONTENT_SURFACE_SHOWN_TIME)
            }
        }
    }

    private func enqueueStatsEvent(defaults: UserDefaults, type: String, userInfo: [String: Any]) {
        var queue: [[String: Any]] = []
        if let existingData = defaults.data(forKey: Self.KEY_STATS_EVENTS_QUEUE),
           let parsed = try? JSONSerialization.jsonObject(with: existingData) as? [[String: Any]] {
            queue = parsed
        }

        var event: [String: Any] = [
            "event_id": UUID().uuidString,
            "type": type,
            "occurred_at_ms": Int64(Date().timeIntervalSince1970 * 1000),
        ]
        if let contentType = userInfo["contentType"] as? String { event["contentType"] = contentType }
        if let surahId = userInfo["surahId"] as? Int { event["surahId"] = surahId }
        if let ayahNum = userInfo["ayahNum"] as? Int { event["ayahNum"] = ayahNum }
        if let endAyahNum = userInfo["endAyahNum"] as? Int { event["endAyahNum"] = endAyahNum }
        if let reference = userInfo["reference"] as? String { event["reference"] = reference }
        if let categoryName = userInfo["categoryName"] as? String { event["categoryName"] = categoryName }
        if let adhkarId = userInfo["adhkarId"] as? Int { event["adhkarId"] = adhkarId }

        queue.append(event)
        if let data = try? JSONSerialization.data(withJSONObject: queue, options: []) {
            defaults.set(data, forKey: Self.KEY_STATS_EVENTS_QUEUE)
        }
    }
}
