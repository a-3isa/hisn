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
}
