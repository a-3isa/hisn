import DeviceActivity
import Foundation
import UserNotifications

// T007-T008: DeviceActivityMonitor extension - when user opens blocked app, schedule content notification
// Reads blocked bundle IDs and scheduled content from App Group; uses UNUserNotificationCenter (extension runs in separate process)
class DeviceActivityMonitorExtension: DeviceActivityMonitor {

    private static let APP_GROUP_ID = "group.com.ahmed.hisn"

    private func getUserDefaults() -> UserDefaults? {
        UserDefaults(suiteName: Self.APP_GROUP_ID)
    }

    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activityName: String) {
        // User used a blocked app for threshold duration (e.g. 1 sec) - schedule content notification
        scheduleContentNotificationFromAppGroup()
    }

    private func scheduleContentNotificationFromAppGroup() {
        guard let defaults = getUserDefaults() else { return }
        guard let title = defaults.string(forKey: "content_notification_title"),
              let body = defaults.string(forKey: "content_notification_body"),
              let intervalMinutes = defaults.object(forKey: "content_notification_interval_minutes") as? Int,
              intervalMinutes > 0 else { return }
        let lastDismissTime = Int64(defaults.integer(forKey: "content_notification_last_dismiss_time"))
        var userInfo: [String: Any] = ["type": "content_reminder"]
        if let data = defaults.data(forKey: "content_notification_userinfo"),
           let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            userInfo = parsed
        }
        // Show content notification 1s after user opened blocked app (trigger is "opened blocked app", not interval)
        let delaySeconds = 1

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = userInfo
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(delaySeconds), repeats: false)
        let request = UNNotificationRequest(identifier: "hesn_blocked_app_reminder", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { _ in }
    }
}
