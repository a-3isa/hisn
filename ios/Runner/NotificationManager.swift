import Foundation
import UserNotifications
import Flutter

class NotificationManager: NSObject, UNUserNotificationCenterDelegate {

    private let contentReminderCategoryId = "HESN_CONTENT_REMINDER"
    private let prayerReminderCategoryId = "HESN_PRAYER_REMINDER"
    /// All content-reminder request identifiers share this prefix (single legacy id
    /// "hesn_content_reminder" plus batch ids "hesn_content_reminder_b0..N") so they
    /// can be cleared as a group on foreground.
    static let contentReminderIdPrefix = "hesn_content_reminder"
    private let flutterChannel: FlutterMethodChannel
    /// Channel to notify Flutter when content reminder notification is consumed.
    var contentNotificationChannel: FlutterMethodChannel?

    init(flutterChannel: FlutterMethodChannel) {
        self.flutterChannel = flutterChannel
        super.init()
        registerNotificationCategories()
    }

    private func sanitizeContentText(_ text: String) -> String {
        // Preserve content verbatim (parentheses carry references like "(2:255)").
        return text
    }

    private func buildStatsPayload(from userInfo: [AnyHashable: Any]) -> [String: Any] {
        var payload: [String: Any] = [:]
        if let v = userInfo["contentType"] as? String { payload["contentType"] = v }
        if let v = userInfo["surahId"] as? Int { payload["surahId"] = v }
        else if let v = userInfo["surahId"] as? NSNumber { payload["surahId"] = v.intValue }
        if let v = userInfo["ayahNum"] as? Int { payload["ayahNum"] = v }
        else if let v = userInfo["ayahNum"] as? NSNumber { payload["ayahNum"] = v.intValue }
        if let v = userInfo["endAyahNum"] as? Int, v > 0 { payload["endAyahNum"] = v }
        else if let v = userInfo["endAyahNum"] as? NSNumber, v.intValue > 0 { payload["endAyahNum"] = v.intValue }
        if let v = userInfo["reference"] as? String { payload["reference"] = v }
        if let v = userInfo["categoryName"] as? String { payload["categoryName"] = v }
        if let v = userInfo["adhkarId"] as? Int { payload["adhkarId"] = v }
        else if let v = userInfo["adhkarId"] as? NSNumber { payload["adhkarId"] = v.intValue }
        return payload
    }

    private func registerNotificationCategories() {
        let contentCategory = UNNotificationCategory(
            identifier: contentReminderCategoryId,
            actions: [],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        let prayerCategory = UNNotificationCategory(
            identifier: prayerReminderCategoryId,
            actions: [],
            intentIdentifiers: [],
            options: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([contentCategory, prayerCategory])
    }

    func requestPermission(completion: ((Bool) -> Void)? = nil) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            print("Notification permission granted: \(granted)")
            if let error = error {
                print("Notification permission error: \(error)")
            }
            // Fires for already-authorized launches too (granted resolves without a prompt),
            // so callers can defer scheduling until authorization is known.
            DispatchQueue.main.async { completion?(granted) }
        }
    }

    func scheduleNotification(title: String, body: String, userInfo: [String: Any], delay: TimeInterval) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = userInfo

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        let request = UNNotificationRequest(identifier: "ayah_reflection", content: content, trigger: trigger)

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("Error scheduling notification: \(error)")
            } else {
                print("Notification scheduled successfully")
            }
        }
    }

    /// Build userInfo for content reminder from Flutter args.
    func buildContentReminderUserInfo(from args: [String: Any]) -> [String: Any] {
        var userInfo: [String: Any] = ["type": "content_reminder"]
        if let ct = args["contentType"] as? String { userInfo["contentType"] = ct }
        if let s = args["surahId"] as? Int { userInfo["surahId"] = s }
        if let a = args["ayahNum"] as? Int { userInfo["ayahNum"] = a }
        if let e = args["endAyahNum"] as? Int { userInfo["endAyahNum"] = e }
        if let r = args["reference"] as? String { userInfo["reference"] = r }
        if let cat = args["categoryName"] as? String { userInfo["categoryName"] = cat }
        if let aid = args["adhkarId"] as? Int { userInfo["adhkarId"] = aid }
        return userInfo
    }

    /// Schedule the content reminder notification.
    func scheduleContentNotification(title: String, body: String, delaySeconds: Int, userInfo: [String: Any] = ["type": "content_reminder"]) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            let status = settings.authorizationStatus
            guard status == .authorized || status == .provisional || status == .ephemeral else {
                print("Content notification skipped: authorization status \(status.rawValue)")
                return
            }
            let content = UNMutableNotificationContent()
            content.title = self.sanitizeContentText(title)
            content.body = self.sanitizeContentText(body)
            content.sound = .default
            content.userInfo = userInfo
            content.categoryIdentifier = self.contentReminderCategoryId

            let delay = TimeInterval(max(1, delaySeconds))
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            let request = UNNotificationRequest(identifier: "hesn_content_reminder", content: content, trigger: trigger)

            UNUserNotificationCenter.current().add(request) { error in
                if let error = error {
                    print("Error scheduling content notification: \(error)")
                } else {
                    print("Content reminder notification scheduled in \(delay)s")
                    AppGroupManager.markContentSurfaceShown()
                    var payload: [String: Any] = [:]
                    if let contentType = userInfo["contentType"] as? String { payload["contentType"] = contentType }
                    if let surahId = userInfo["surahId"] as? Int { payload["surahId"] = surahId }
                    if let ayahNum = userInfo["ayahNum"] as? Int { payload["ayahNum"] = ayahNum }
                    if let endAyahNum = userInfo["endAyahNum"] as? Int { payload["endAyahNum"] = endAyahNum }
                    if let reference = userInfo["reference"] as? String { payload["reference"] = reference }
                    if let categoryName = userInfo["categoryName"] as? String { payload["categoryName"] = categoryName }
                    if let adhkarId = userInfo["adhkarId"] as? Int { payload["adhkarId"] = adhkarId }
                    AppGroupManager.enqueueStatsEvent(type: "notification_shown", userInfo: payload)
                }
            }
        }
    }

    /// Remove every pending content-reminder request (legacy single + batch).
    /// Called on foreground so queued reminders don't surface as banners while
    /// the app is active.
    func removePendingContentReminders() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests
                .map { $0.identifier }
                .filter { $0.hasPrefix(NotificationManager.contentReminderIdPrefix) }
            if !ids.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: ids)
            }
        }
    }

    /// Schedule a batch of future content reminders, each with its own delay and
    /// payload. iOS keeps delivering these even after the app is force-quit, which
    /// the single-shot path could not. Each item: title, body, delaySeconds, userInfo.
    func scheduleContentNotificationBatch(items: [[String: Any]], completion: (() -> Void)? = nil) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            let status = settings.authorizationStatus
            guard status == .authorized || status == .provisional || status == .ephemeral else {
                print("Content batch skipped: authorization status \(status.rawValue)")
                completion?()
                return
            }
            center.getPendingNotificationRequests { pending in
                // Clear any prior content reminders so re-scheduling at each pause
                // does not accumulate duplicates.
                let stale = pending
                    .map { $0.identifier }
                    .filter { $0.hasPrefix(NotificationManager.contentReminderIdPrefix) }
                if !stale.isEmpty {
                    center.removePendingNotificationRequests(withIdentifiers: stale)
                }

                var scheduled = 0
                for (index, item) in items.enumerated() {
                    guard let title = item["title"] as? String,
                          let body = item["body"] as? String,
                          let delaySeconds = item["delaySeconds"] as? Int else { continue }
                    let userInfo = (item["userInfo"] as? [String: Any]) ?? ["type": "content_reminder"]

                    let content = UNMutableNotificationContent()
                    content.title = self.sanitizeContentText(title)
                    if let subtitle = item["subtitle"] as? String, !subtitle.isEmpty {
                        content.subtitle = self.sanitizeContentText(subtitle)
                    }
                    content.body = self.sanitizeContentText(body)
                    content.sound = .default
                    content.userInfo = userInfo
                    content.categoryIdentifier = self.contentReminderCategoryId

                    let delay = TimeInterval(max(1, delaySeconds))
                    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
                    let id = "\(NotificationManager.contentReminderIdPrefix)_b\(index)"
                    let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
                    center.add(request) { error in
                        if let error = error {
                            print("Error scheduling batch content item \(index): \(error)")
                        }
                    }
                    scheduled += 1
                }

                if scheduled > 0 {
                    AppGroupManager.markContentSurfaceShown()
                    // Count one "shown" per scheduling cycle for the soonest item
                    // (parity with the prior single-shot path's stats behaviour).
                    // Use buildStatsPayload so the userInfo's own "type" key does not
                    // clobber the "notification_shown" event type.
                    if let first = items.first, let ui = first["userInfo"] as? [String: Any] {
                        let payload = self.buildStatsPayload(from: ui)
                        AppGroupManager.enqueueStatsEvent(type: "notification_shown", userInfo: payload)
                    }
                }
                print("Scheduled \(scheduled) content reminders (batch)")
                completion?()
            }
        }
    }

    // Handle notification response when app is in foreground or background.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        print("Notification received with info: \(userInfo)")

        if (userInfo["type"] as? String) == "content_reminder" {
            // Keep App Group cooldown/source-of-truth aligned even before
            // Flutter callback handling completes.
            // Keep payload for extension/cold-start rescheduling; only update cooldown timestamp here.
            AppGroupManager.markContentNotificationConsumed(clearPayload: false)
            let payload = buildStatsPayload(from: userInfo)
            if response.actionIdentifier == UNNotificationDismissActionIdentifier {
                AppGroupManager.enqueueStatsEvent(type: "notification_clear", userInfo: payload)
            } else {
                AppGroupManager.enqueueStatsEvent(type: "notification_tap", userInfo: payload)
            }
            DispatchQueue.main.async {
                if response.actionIdentifier == UNNotificationDismissActionIdentifier {
                    // User swiped to dismiss — no navigation
                    self.contentNotificationChannel?.invokeMethod("contentNotificationDismissed", arguments: userInfo)
                } else {
                    // User tapped the notification — navigate to content
                    self.contentNotificationChannel?.invokeMethod("contentNotificationTapped", arguments: userInfo)
                }
            }
            completionHandler()
            return
        }

        DispatchQueue.main.async {
            self.flutterChannel.invokeMethod("navigateToContent", arguments: userInfo)
        }

        completionHandler()
    }

    // Show notification even when app is in foreground.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }
}
