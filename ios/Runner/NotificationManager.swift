import Foundation
import UserNotifications
import Flutter

class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    
    private let flutterChannel: FlutterMethodChannel
    /// Channel to notify Flutter when content reminder notification is dismissed (tapped)
    var contentNotificationChannel: FlutterMethodChannel?
    
    init(flutterChannel: FlutterMethodChannel) {
        self.flutterChannel = flutterChannel
        super.init()
    }

    private func sanitizeContentText(_ text: String) -> String {
        return text.replacingOccurrences(of: "(", with: "").replacingOccurrences(of: ")", with: "")
    }
    
    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            print("Notification permission granted: \(granted)")
            if let error = error {
                print("Notification permission error: \(error)")
            }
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
    
    /// Build userInfo for content reminder from Flutter args (T040: navigation args for chunk)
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
    
    /// Schedule the "content reminder" notification (US4: verse/dhikr when app backgrounded).
    /// T038: Content comes from scheduled_content via Flutter.
    /// T039: Title "القرآن الكريم" or "حِصْن المُسلم"; body = Arabic chunk + reference.
    /// T040: userInfo contains chunk args so tap opens app and navigates to reader.
    /// FR-004: Check authorization before scheduling; gracefully skip if denied.
    func scheduleContentNotification(title: String, body: String, delaySeconds: Int, userInfo: [String: Any] = ["type": "content_reminder"]) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized else {
                print("Content notification skipped: authorization status \(settings.authorizationStatus.rawValue)")
                return
            }
            let content = UNMutableNotificationContent()
            content.title = self.sanitizeContentText(title)
            content.body = self.sanitizeContentText(body)
            content.sound = .default
            content.userInfo = userInfo

            let delay = TimeInterval(max(1, delaySeconds))
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            let request = UNNotificationRequest(identifier: "hesn_content_reminder", content: content, trigger: trigger)

            UNUserNotificationCenter.current().add(request) { error in
                if let error = error {
                    print("Error scheduling content notification: \(error)")
                } else {
                    print("Content reminder notification scheduled in \(delay)s")
                }
            }
        }
    }
    
    // Handle notification tap when app is in foreground or background
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        print("Notification received with info: \(userInfo)")
        
        // T009: Pass userInfo (contentType, surahId, ayahNum, adhkarId, categoryName) so Flutter navigates to chunk.
        if (userInfo["type"] as? String) == "content_reminder" {
            DispatchQueue.main.async {
                self.contentNotificationChannel?.invokeMethod("contentNotificationDismissed", arguments: userInfo)
            }
            completionHandler()
            return
        }
        
        // Notify Flutter to navigate
        DispatchQueue.main.async {
            self.flutterChannel.invokeMethod("navigateToContent", arguments: userInfo)
        }
        
        completionHandler()
    }
    
    // Show notification even when app is in foreground
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }
}
