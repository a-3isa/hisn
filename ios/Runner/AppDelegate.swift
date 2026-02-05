import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  
  // Keep strong references to managers
  var screenTimeManager: ScreenTimeManager?
  var unlockCoordinator: UnlockCoordinator?
  var notificationManager: NotificationManager?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    
    // 1. Restore shields FIRST (blocking is active immediately)
    ScreenTimeService.shared.restoreShieldsOnLaunch()
    
    // Note: Prayer scheduling is Android-only (uses AlarmManager + BootWorker).
    // iOS does not implement prayer notifications; prayer times are for in-app display only.
    // Flutter's PrayerService communicates only with Android via 'com.hesn.app/prayer' channel.
    
    // Register iOS Shield MethodChannel
    let controller = window?.rootViewController as! FlutterViewController
    let iosShieldChannel = FlutterMethodChannel(
      name: "com.hesn.app/ios_shield",
      binaryMessenger: controller.binaryMessenger
    )
    
    // Initialize Managers
    let notifManager = NotificationManager(flutterChannel: iosShieldChannel)
    self.notificationManager = notifManager
    
    self.screenTimeManager = ScreenTimeManager(channel: iosShieldChannel)
    self.unlockCoordinator = UnlockCoordinator(flutterChannel: iosShieldChannel, notificationManager: notifManager)
    
    // Restore unlock state immediately (matches Android BootWorker)
    self.unlockCoordinator?.restoreState()
    
    // Set Handlers
    if let handle = self.screenTimeManager?.handle {
        iosShieldChannel.setMethodCallHandler(handle)
    }
    
    UNUserNotificationCenter.current().delegate = notifManager
    notifManager.requestPermission()
    
    // Start Coordinators
    self.unlockCoordinator?.startObserving()
    
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
    
  // MARK: - Notification Tracking
  // Track notification arrival to suppress unlocking (10s window)
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    print("Notification willPresent, updating suppression timer")
    self.unlockCoordinator?.lastNotificationTime = Date().timeIntervalSince1970
    
    // Call super/delegate logic if needed, or default behavior
    if let notifManager = self.notificationManager {
        notifManager.userNotificationCenter(center, willPresent: notification, withCompletionHandler: completionHandler)
    } else {
        completionHandler([.alert, .badge, .sound])
    }
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    print("Notification didReceive, updating suppression timer")
    self.unlockCoordinator?.lastNotificationTime = Date().timeIntervalSince1970
    
    // Delegate to existing manager
    if let notifManager = self.notificationManager {
        notifManager.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler)
    } else {
        completionHandler()
    }
  }
}
