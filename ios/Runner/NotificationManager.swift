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
    
    /// Schedule the "content reminder" notification (verse/dhikr when user hasn't opened blocked app for a while)
    func scheduleContentNotification(title: String, body: String, delaySeconds: Int) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["type": "content_reminder"]
        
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
    
    // Handle notification tap when app is in foreground or background
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        print("Notification received with info: \(userInfo)")
        
        // Content reminder notification: tell Flutter to advance progress and clear state
        if (userInfo["type"] as? String) == "content_reminder" {
            DispatchQueue.main.async {
                self.contentNotificationChannel?.invokeMethod("contentNotificationDismissed", arguments: nil)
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
