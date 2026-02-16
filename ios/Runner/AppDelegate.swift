import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {

#if !HESN_NO_FAMILY_CONTROLS
  var screenTimeManager: ScreenTimeManager?
  var unlockCoordinator: UnlockCoordinator?
#endif
  var notificationManager: NotificationManager?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

#if !HESN_NO_FAMILY_CONTROLS
    // 1. Restore shields FIRST (blocking is active immediately)
    ScreenTimeService.shared.restoreShieldsOnLaunch()
#endif

    // Register iOS Shield MethodChannel (used for Screen Time when FC enabled; no-op when HESN_NO_FAMILY_CONTROLS)
    let controller = window?.rootViewController as! FlutterViewController
    let iosShieldChannel = FlutterMethodChannel(
      name: "com.ahmed.app/ios_shield",
      binaryMessenger: controller.binaryMessenger
    )

    // Content notification channel (verse/dhikr when user hasn't opened blocked app for a while)
    let contentNotificationChannel = FlutterMethodChannel(
      name: "com.ahmed.app/content_notification",
      binaryMessenger: controller.binaryMessenger
    )

    // Initialize NotificationManager (always; used for content notifications)
    let notifManager = NotificationManager(flutterChannel: iosShieldChannel)
    self.notificationManager = notifManager
    notifManager.contentNotificationChannel = contentNotificationChannel

    // T005/T012: Pre-schedule content notification from App Group when eligible (US2: notifications when app killed)
    scheduleContentNotificationFromAppGroupIfEligible(notificationManager: notifManager)

#if !HESN_NO_FAMILY_CONTROLS
    self.screenTimeManager = ScreenTimeManager(channel: iosShieldChannel)
    self.unlockCoordinator = UnlockCoordinator(flutterChannel: iosShieldChannel, notificationManager: notifManager)
    self.unlockCoordinator?.restoreState()
    if let handle = self.screenTimeManager?.handle {
        iosShieldChannel.setMethodCallHandler(handle)
    }
    self.unlockCoordinator?.startObserving()
#else
    // No Family Controls: Flutter uses notification-only; any shield calls get notImplemented
    iosShieldChannel.setMethodCallHandler { _, result in
        result(FlutterMethodNotImplemented)
    }
#endif

    contentNotificationChannel.setMethodCallHandler { call, result in
        if call.method == "scheduleContentNotification" {
            guard let args = call.arguments as? [String: Any],
                  let title = args["title"] as? String,
                  let body = args["body"] as? String,
                  let delaySeconds = args["delaySeconds"] as? Int else {
                result(FlutterError(code: "INVALID_ARGS", message: "title, body, delaySeconds required", details: nil))
                return
            }
            // T038: Content comes from Flutter which reads scheduled_content or prefetch_index
            // T039: Title "القرآن الكريم" or "حِصْن المُسلم"; body = Arabic chunk + reference
            let userInfo = notifManager.buildContentReminderUserInfo(from: args)
            notifManager.scheduleContentNotification(title: title, body: body, delaySeconds: delaySeconds, userInfo: userInfo)
            // T004/T006: Write to App Group for native pre-scheduling and DeviceActivityMonitor
            if let intervalMinutes = args["intervalMinutes"] as? Int,
               let lastDismissTime = args["lastDismissTime"] as? Int {
                let showDuringUsage = args["showDuringUsage"] as? Bool ?? false
                AppGroupManager.writeContentNotification(
                    title: title, body: body, userInfo: userInfo,
                    intervalMinutes: intervalMinutes, lastDismissTime: Int64(lastDismissTime),
                    showDuringUsage: showDuringUsage
                )
            }
            result(nil)
        } else if call.method == "writeContentNotificationToAppGroup" {
            guard let args = call.arguments as? [String: Any],
                  let title = args["title"] as? String,
                  let body = args["body"] as? String,
                  let intervalMinutes = args["intervalMinutes"] as? Int,
                  let lastDismissTime = args["lastDismissTime"] as? Int else {
                result(FlutterError(code: "INVALID_ARGS", message: "title, body, intervalMinutes, lastDismissTime required", details: nil))
                return
            }
            let showDuringUsage = args["showDuringUsage"] as? Bool ?? false
            var userInfo: [String: Any] = ["type": "content_reminder"]
            if let ct = args["contentType"] as? String { userInfo["contentType"] = ct }
            if let s = args["surahId"] as? Int { userInfo["surahId"] = s }
            if let a = args["ayahNum"] as? Int { userInfo["ayahNum"] = a }
            if let e = args["endAyahNum"] as? Int { userInfo["endAyahNum"] = e }
            if let r = args["reference"] as? String { userInfo["reference"] = r }
            if let cat = args["categoryName"] as? String { userInfo["categoryName"] = cat }
            if let aid = args["adhkarId"] as? Int { userInfo["adhkarId"] = aid }
            AppGroupManager.writeContentNotification(
                title: title, body: body, userInfo: userInfo,
                intervalMinutes: intervalMinutes, lastDismissTime: Int64(lastDismissTime),
                showDuringUsage: showDuringUsage
            )
            result(nil)
        } else {
            result(FlutterMethodNotImplemented)
        }
    }
    
    // Set delegate to self (FlutterAppDelegate) so plugins (e.g. Firebase) can swizzle it.
    // We manually forward to our custom manager in the delegate methods below.
    UNUserNotificationCenter.current().delegate = self
    notifManager.requestPermission()

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    // T014: Cancel during-usage interval notification when user returns to Hesn
    UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["hesn_blocked_app_during_usage"])
    super.applicationDidBecomeActive(application)
  }
    
  // MARK: - Notification Tracking
  // Track notification arrival to suppress unlocking (10s window)
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
#if !HESN_NO_FAMILY_CONTROLS
    self.unlockCoordinator?.lastNotificationTime = Date().timeIntervalSince1970
#endif
    if let notifManager = self.notificationManager {
        notifManager.userNotificationCenter(center, willPresent: notification, withCompletionHandler: completionHandler)
    } else {
        completionHandler([.alert, .badge, .sound])
    }
  }

  /// T005: Read from App Group and schedule content notification when eligible (for US2 pre-scheduling)
  private func scheduleContentNotificationFromAppGroupIfEligible(notificationManager: NotificationManager) {
    guard let data = AppGroupManager.readContentNotification() else { return }
    let intervalMs = Int64(data.intervalMinutes) * 60 * 1000
    let now = Int64(Date().timeIntervalSince1970 * 1000)
    let elapsed = data.lastDismissTime > 0 ? (now - data.lastDismissTime) : intervalMs
    guard elapsed >= intervalMs else { return }
    let delaySeconds = max(1, Int((intervalMs - elapsed) / 1000))
    notificationManager.scheduleContentNotification(
      title: data.title, body: data.body, delaySeconds: delaySeconds, userInfo: data.userInfo
    )
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
#if !HESN_NO_FAMILY_CONTROLS
    self.unlockCoordinator?.lastNotificationTime = Date().timeIntervalSince1970
#endif
    if let notifManager = self.notificationManager {
        notifManager.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler)
    } else {
        completionHandler()
    }
  }
}
