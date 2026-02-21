import Flutter
import UIKit
import CoreLocation
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, CLLocationManagerDelegate {

#if !HESN_NO_FAMILY_CONTROLS
  var screenTimeManager: ScreenTimeManager?
  var unlockCoordinator: UnlockCoordinator?
#endif
  var notificationManager: NotificationManager?
  private var statsChannel: FlutterMethodChannel?
  private let prayerNotificationScheduler = PrayerNotificationScheduler()

  private var locationManager: CLLocationManager?
  private var locationPermissionResult: FlutterResult?
  private var pendingLocationResult: FlutterResult?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

#if !HESN_NO_FAMILY_CONTROLS
    ScreenTimeService.shared.restoreShieldsOnLaunch()
#endif

    let controller = window?.rootViewController as! FlutterViewController
    let iosShieldChannel = FlutterMethodChannel(
      name: "com.ahmed.app/ios_shield",
      binaryMessenger: controller.binaryMessenger
    )

    let contentNotificationChannel = FlutterMethodChannel(
      name: "com.ahmed.app/content_notification",
      binaryMessenger: controller.binaryMessenger
    )

    let prayerChannel = FlutterMethodChannel(
      name: "com.ahmed.app/prayer",
      binaryMessenger: controller.binaryMessenger
    )

    let statsChannel = FlutterMethodChannel(
      name: "com.ahmed.app/stats",
      binaryMessenger: controller.binaryMessenger
    )
    self.statsChannel = statsChannel

    let notifManager = NotificationManager(flutterChannel: iosShieldChannel)
    self.notificationManager = notifManager
    notifManager.contentNotificationChannel = contentNotificationChannel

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
    iosShieldChannel.setMethodCallHandler { _, result in
        result(FlutterMethodNotImplemented)
    }
#endif

    prayerChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.handlePrayerMethodCall(call, result: result)
    }

    contentNotificationChannel.setMethodCallHandler { call, result in
        if call.method == "scheduleContentNotification" {
            guard let args = call.arguments as? [String: Any],
                  let title = args["title"] as? String,
                  let body = args["body"] as? String,
                  let delaySeconds = args["delaySeconds"] as? Int else {
                result(FlutterError(code: "INVALID_ARGS", message: "title, body, delaySeconds required", details: nil))
                return
            }
            let userInfo = notifManager.buildContentReminderUserInfo(from: args)
            notifManager.scheduleContentNotification(title: title, body: body, delaySeconds: delaySeconds, userInfo: userInfo)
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

    UNUserNotificationCenter.current().delegate = self
    notifManager.requestPermission()
    prayerNotificationScheduler.schedulePrayerNotifications()
    _ = processQueuedStatsEvents(notifyFlutter: false)

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["hesn_blocked_app_during_usage"])
    _ = processQueuedStatsEvents(notifyFlutter: true)
    super.applicationDidBecomeActive(application)
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    _ = processQueuedStatsEvents(notifyFlutter: true)
#if !HESN_NO_FAMILY_CONTROLS
    self.unlockCoordinator?.lastNotificationTime = Date().timeIntervalSince1970
#endif
    if let notifManager = self.notificationManager {
        notifManager.userNotificationCenter(center, willPresent: notification, withCompletionHandler: completionHandler)
    } else {
        completionHandler([.alert, .badge, .sound])
    }
  }

  private func scheduleContentNotificationFromAppGroupIfEligible(notificationManager: NotificationManager) {
    guard let data = AppGroupManager.readContentNotification() else { return }
    let intervalMs = Int64(data.intervalMinutes) * 60 * 1000
    let now = Int64(Date().timeIntervalSince1970 * 1000)
    let elapsed = data.lastDismissTime > 0 ? max<Int64>(0, now - data.lastDismissTime) : intervalMs
    let remainingMs = max<Int64>(0, intervalMs - elapsed)
    let delaySeconds = max(1, Int((remainingMs + 999) / 1000))
    notificationManager.scheduleContentNotification(
      title: data.title, body: data.body, delaySeconds: delaySeconds, userInfo: data.userInfo
    )
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    _ = processQueuedStatsEvents(notifyFlutter: true)
#if !HESN_NO_FAMILY_CONTROLS
    self.unlockCoordinator?.lastNotificationTime = Date().timeIntervalSince1970
#endif
    if let notifManager = self.notificationManager {
        notifManager.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler)
    } else {
        completionHandler()
    }
    _ = processQueuedStatsEvents(notifyFlutter: true)
  }

  @discardableResult
  private func processQueuedStatsEvents(notifyFlutter: Bool) -> Bool {
    let migrationVersionKey = "flutter.stats_native_migration_version"
    let processedIdsKey = "flutter.stats_processed_event_ids"
    let maxProcessedIds = 1000

    if UserDefaults.standard.integer(forKey: migrationVersionKey) < 1 {
      UserDefaults.standard.set(1, forKey: migrationVersionKey)
    }

    let events = AppGroupManager.consumeStatsEventsQueue()
    if events.isEmpty { return false }

    var processedIds = Set(UserDefaults.standard.stringArray(forKey: processedIdsKey) ?? [])
    var stats = loadStatsDictionary()
    var didMutate = false
    var consumedEventIds: [String] = []

    for event in events {
      let eventId = (event["event_id"] as? String) ?? UUID().uuidString
      if processedIds.contains(eventId) {
        continue
      }
      consumedEventIds.append(eventId)
      if applyStatsEvent(event, to: &stats) {
        didMutate = true
      }
      processedIds.insert(eventId)
    }

    if !didMutate {
      return false
    }

    guard let encoded = try? JSONSerialization.data(withJSONObject: stats, options: []),
          let json = String(data: encoded, encoding: .utf8) else {
      // Requeue events if serialization fails so they are not lost.
      let failedEvents = events.filter { event in
        guard let id = event["event_id"] as? String else { return true }
        return consumedEventIds.contains(id)
      }
      AppGroupManager.prependStatsEventsQueue(failedEvents)
      return false
    }

    UserDefaults.standard.set(json, forKey: "flutter.user_stats")
    UserDefaults.standard.set(json, forKey: "user_stats")

    var ids = Array(processedIds)
    if ids.count > maxProcessedIds {
      ids = Array(ids.suffix(maxProcessedIds))
    }
    UserDefaults.standard.set(ids, forKey: processedIdsKey)

    if notifyFlutter {
      DispatchQueue.main.async { [weak self] in
        self?.statsChannel?.invokeMethod("onStatsUpdated", arguments: nil)
      }
    }
    return true
  }

  private func loadStatsDictionary() -> [String: Any] {
    let raw =
      UserDefaults.standard.string(forKey: "flutter.user_stats")
      ?? UserDefaults.standard.string(forKey: "user_stats")
    guard let raw, let data = raw.data(using: .utf8) else {
      return [:]
    }
    guard let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      return [:]
    }
    return parsed
  }

  private func applyStatsEvent(_ event: [String: Any], to stats: inout [String: Any]) -> Bool {
    guard let type = event["type"] as? String else { return false }
    let todayKey = currentDateKey()

    switch type {
    case "notification_shown":
      incrementTotal(&stats, todayKey: todayKey)
      if let contentId = buildContentId(from: event) {
        incrementContentViewed(&stats, contentId: contentId)
      }
      incrementQuranAyahsRead(&stats, todayKey: todayKey, event: event)
      updateLastActivityDate(&stats)
      return true
    case "notification_tap":
      incrementDecision(&stats, todayKey: todayKey, closedApp: true)
      updateLastActivityDate(&stats)
      return true
    case "notification_clear":
      incrementDecision(&stats, todayKey: todayKey, closedApp: false)
      updateLastActivityDate(&stats)
      return true
    default:
      return false
    }
  }

  private func incrementTotal(_ stats: inout [String: Any], todayKey: String) {
    let total = intValue(stats["totalInterruptions"]) ?? 0
    stats["totalInterruptions"] = total + 1

    var weekly = intMap(stats["weeklyData"])
    weekly[todayKey] = (weekly[todayKey] ?? 0) + 1
    stats["weeklyData"] = weekly
  }

  private func incrementDecision(_ stats: inout [String: Any], todayKey: String, closedApp: Bool) {
    if closedApp {
      let closed = intValue(stats["timesClosedApp"]) ?? 0
      stats["timesClosedApp"] = closed + 1

      var weeklyClosed = intMap(stats["weeklyClosedData"])
      weeklyClosed[todayKey] = (weeklyClosed[todayKey] ?? 0) + 1
      stats["weeklyClosedData"] = weeklyClosed

      let saved = intValue(stats["totalTimeSavedSeconds"]) ?? 0
      stats["totalTimeSavedSeconds"] = saved + 300
    } else {
      let continued = intValue(stats["timesContinued"]) ?? 0
      stats["timesContinued"] = continued + 1
    }
  }

  private func incrementContentViewed(_ stats: inout [String: Any], contentId: String) {
    var contentViewed = intMap(stats["contentViewed"])
    contentViewed[contentId] = (contentViewed[contentId] ?? 0) + 1
    stats["contentViewed"] = contentViewed
  }

  private func incrementQuranAyahsRead(
    _ stats: inout [String: Any],
    todayKey: String,
    event: [String: Any]
  ) {
    guard let range = quranAyahRange(from: event) else { return }
    let span = range.endAyah - range.startAyah + 1
    if span <= 0 { return }

    let total = intValue(stats["quranAyahsReadTotal"]) ?? 0
    stats["quranAyahsReadTotal"] = total + span

    var weekly = intMap(stats["weeklyQuranAyahsReadData"])
    weekly[todayKey] = (weekly[todayKey] ?? 0) + span
    stats["weeklyQuranAyahsReadData"] = weekly

    // v1 tracking stores one counter per ayah key ("surah:ayah") for accurate unique/repeated metrics.
    let trackingVersion = intValue(stats["quranAyahTrackingVersion"]) ?? 0
    var quranAyahViewed = trackingVersion >= 1 ? intMap(stats["quranAyahViewed"]) : [:]

    if range.endAyah >= range.startAyah {
      for ayah in range.startAyah...range.endAyah {
        let key = "\(range.surahId):\(ayah)"
        quranAyahViewed[key] = (quranAyahViewed[key] ?? 0) + 1
      }
    }

    stats["quranAyahViewed"] = quranAyahViewed
    stats["quranAyahTrackingVersion"] = 1
  }

  private func updateLastActivityDate(_ stats: inout [String: Any]) {
    let formatter = ISO8601DateFormatter()
    stats["lastActivityDate"] = formatter.string(from: Date())
  }

  private func buildContentId(from event: [String: Any]) -> String? {
    let contentType = (event["contentType"] as? String ?? "").lowercased()
    if contentType == "quran" {
      guard let surahId = intValue(event["surahId"]),
            let ayahNum = intValue(event["endAyahNum"] ?? event["ayahNum"]),
            surahId > 0, ayahNum > 0 else {
        return nil
      }
      return "q_\(surahId)_\(ayahNum)"
    }

    if let adhkarId = intValue(event["adhkarId"]), adhkarId > 0 {
      return "s_adhkar_\(adhkarId)"
    }
    if let categoryName = event["categoryName"] as? String {
      let safe = categoryName.replacingOccurrences(of: "[^a-zA-Z0-9]", with: "", options: .regularExpression)
      return safe.isEmpty ? nil : "s_\(safe)"
    }
    return nil
  }

  private struct QuranAyahRange {
    let surahId: Int
    let startAyah: Int
    let endAyah: Int
  }

  private func quranAyahRange(from event: [String: Any]) -> QuranAyahRange? {
    let contentType = (event["contentType"] as? String ?? "").lowercased()
    guard contentType == "quran" else { return nil }

    guard let startSurah = intValue(event["surahId"]),
          startSurah > 0 else {
      return nil
    }

    let startAyah =
      intValue(event["ayahNum"])
      ?? intValue(event["endAyahNum"])
    guard let startAyah, startAyah > 0 else {
      return nil
    }

    let endSurah = intValue(event["endSurahId"] ?? event["surahId"]) ?? startSurah
    let endAyah = intValue(event["endAyahNum"] ?? event["ayahNum"]) ?? startAyah
    if endSurah <= 0 || endAyah <= 0 {
      return QuranAyahRange(surahId: startSurah, startAyah: startAyah, endAyah: startAyah)
    }
    if endSurah != startSurah {
      return QuranAyahRange(surahId: startSurah, startAyah: startAyah, endAyah: startAyah)
    }
    if endAyah < startAyah {
      return QuranAyahRange(surahId: startSurah, startAyah: startAyah, endAyah: startAyah)
    }
    return QuranAyahRange(surahId: startSurah, startAyah: startAyah, endAyah: endAyah)
  }

  private func intMap(_ raw: Any?) -> [String: Int] {
    if let map = raw as? [String: Int] {
      return map
    }
    if let map = raw as? [String: Any] {
      var out: [String: Int] = [:]
      for (key, value) in map {
        if let intVal = intValue(value) {
          out[key] = intVal
        }
      }
      return out
    }
    return [:]
  }

  private func intValue(_ value: Any?) -> Int? {
    if let intValue = value as? Int { return intValue }
    if let number = value as? NSNumber { return number.intValue }
    if let str = value as? String { return Int(str) }
    return nil
  }

  private func currentDateKey() -> String {
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter.string(from: Date())
  }

  private func handlePrayerMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "startPrayerScheduler":
      prayerNotificationScheduler.schedulePrayerNotifications()
      result(true)
    case "stopPrayerScheduler":
      prayerNotificationScheduler.cancelPrayerNotifications()
      result(true)
    case "isPrayerServiceRunning":
      prayerNotificationScheduler.hasPendingPrayerNotifications { isRunning in
        DispatchQueue.main.async {
          result(isRunning)
        }
      }
    case "testAdhan":
      prayerNotificationScheduler.scheduleTestAdhanNotification()
      result(true)
    case "requestLocationPermission":
      requestLocationPermission(result: result)
    case "getCurrentLocation":
      getCurrentLocation(result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func ensureLocationManager() -> CLLocationManager {
    if let manager = locationManager {
      return manager
    }
    let manager = CLLocationManager()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyBest
    locationManager = manager
    return manager
  }

  private func requestLocationPermission(result: @escaping FlutterResult) {
    let manager = ensureLocationManager()
    switch manager.authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse:
      result(true)
    case .denied, .restricted:
      result(false)
    case .notDetermined:
      locationPermissionResult = result
      manager.requestWhenInUseAuthorization()
    @unknown default:
      result(false)
    }
  }

  private func getCurrentLocation(result: @escaping FlutterResult) {
    guard CLLocationManager.locationServicesEnabled() else {
      result(nil)
      return
    }

    let manager = ensureLocationManager()
    switch manager.authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse:
      pendingLocationResult = result
      manager.requestLocation()
    case .notDetermined:
      pendingLocationResult = result
      manager.requestWhenInUseAuthorization()
    case .denied, .restricted:
      result(nil)
    @unknown default:
      result(nil)
    }
  }

  private func handleLocationAuthorizationUpdate(_ status: CLAuthorizationStatus, manager: CLLocationManager) {
    if let permissionResult = locationPermissionResult {
      switch status {
      case .authorizedAlways, .authorizedWhenInUse:
        permissionResult(true)
      case .denied, .restricted:
        permissionResult(false)
      case .notDetermined:
        break
      @unknown default:
        permissionResult(false)
      }
      if status != .notDetermined {
        locationPermissionResult = nil
      }
    }

    if let locationResult = pendingLocationResult {
      switch status {
      case .authorizedAlways, .authorizedWhenInUse:
        manager.requestLocation()
      case .denied, .restricted:
        locationResult(nil)
        pendingLocationResult = nil
      case .notDetermined:
        break
      @unknown default:
        locationResult(nil)
        pendingLocationResult = nil
      }
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    handleLocationAuthorizationUpdate(manager.authorizationStatus, manager: manager)
  }

  func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
    handleLocationAuthorizationUpdate(status, manager: manager)
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard let locationResult = pendingLocationResult else { return }
    guard let location = locations.last else {
      locationResult(nil)
      pendingLocationResult = nil
      return
    }
    locationResult([
      "latitude": location.coordinate.latitude,
      "longitude": location.coordinate.longitude,
    ])
    pendingLocationResult = nil
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    print("Location error: \(error.localizedDescription)")
    if let locationResult = pendingLocationResult {
      locationResult(nil)
      pendingLocationResult = nil
    }
  }
}

private final class PrayerNotificationScheduler {
  private struct PrayerEntry {
    let name: String
    let displayName: String
    let storageKey: String
    let identifier: String
  }

  private let center = UNUserNotificationCenter.current()
  private let testIdentifier = "hesn_prayer_test"
  private let prayerCategoryIdentifier = "HESN_PRAYER_REMINDER"
  private let prayerEntries: [PrayerEntry] = [
    PrayerEntry(name: "fajr", displayName: "Fajr", storageKey: "prayer_time_fajr", identifier: "hesn_prayer_fajr"),
    PrayerEntry(name: "dhuhr", displayName: "Dhuhr", storageKey: "prayer_time_dhuhr", identifier: "hesn_prayer_dhuhr"),
    PrayerEntry(name: "asr", displayName: "Asr", storageKey: "prayer_time_asr", identifier: "hesn_prayer_asr"),
    PrayerEntry(name: "maghrib", displayName: "Maghrib", storageKey: "prayer_time_maghrib", identifier: "hesn_prayer_maghrib"),
    PrayerEntry(name: "isha", displayName: "Isha", storageKey: "prayer_time_isha", identifier: "hesn_prayer_isha"),
  ]

  func schedulePrayerNotifications() {
    center.getNotificationSettings { [weak self] settings in
      guard let self = self else { return }
      let status = settings.authorizationStatus
      guard status == .authorized || status == .provisional || status == .ephemeral else {
        print("Prayer notifications skipped: authorization status \(status.rawValue)")
        return
      }

      self.cancelPrayerNotifications()

      let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
      let calendar = Calendar.current
      let muted = self.readBool(for: "adhan_muted", defaultValue: false)

      for prayer in self.prayerEntries {
        let timestamp = self.readInt64(for: prayer.storageKey)
        guard timestamp > nowMs else { continue }

        let fireDate = Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000.0)
        let dateComponents = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireDate)

        let content = UNMutableNotificationContent()
        content.title = "Prayer Time"
        content.body = "\(prayer.displayName) time"
        content.userInfo = ["type": "prayer_reminder", "prayerName": prayer.name]
        content.categoryIdentifier = prayerCategoryIdentifier
        if #available(iOS 15.0, *) {
          content.interruptionLevel = .timeSensitive
        }
        content.sound = self.notificationSound(muted: muted)

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: false)
        let request = UNNotificationRequest(identifier: prayer.identifier, content: content, trigger: trigger)
        self.center.add(request) { error in
          if let error = error {
            print("Error scheduling prayer notification \(prayer.name): \(error.localizedDescription)")
          }
        }
      }
    }
  }

  func cancelPrayerNotifications() {
    center.removePendingNotificationRequests(withIdentifiers: allIdentifiers())
  }

  func hasPendingPrayerNotifications(completion: @escaping (Bool) -> Void) {
    let identifiers = Set(allIdentifiers())
    center.getPendingNotificationRequests { requests in
      completion(requests.contains { identifiers.contains($0.identifier) })
    }
  }

  func scheduleTestAdhanNotification() {
    center.getNotificationSettings { [weak self] settings in
      guard let self = self else { return }
      let status = settings.authorizationStatus
      guard status == .authorized || status == .provisional || status == .ephemeral else {
        print("Test Adhan skipped: authorization status \(status.rawValue)")
        return
      }

      let muted = self.readBool(for: "adhan_muted", defaultValue: false)
      let content = UNMutableNotificationContent()
      content.title = "Prayer Time"
      content.body = "Test Adhan"
      content.userInfo = ["type": "prayer_reminder", "prayerName": "test"]
      content.categoryIdentifier = prayerCategoryIdentifier
      if #available(iOS 15.0, *) {
        content.interruptionLevel = .timeSensitive
      }
      content.sound = self.notificationSound(muted: muted)

      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
      let request = UNNotificationRequest(identifier: testIdentifier, content: content, trigger: trigger)
      self.center.add(request) { error in
        if let error = error {
          print("Error scheduling test Adhan: \(error.localizedDescription)")
        }
      }
    }
  }

  private func allIdentifiers() -> [String] {
    return prayerEntries.map { $0.identifier } + [testIdentifier]
  }

  private func notificationSound(muted: Bool) -> UNNotificationSound? {
    guard !muted else { return nil }

    if Bundle.main.path(forResource: "adhan", ofType: "mp3") != nil {
      return UNNotificationSound(named: UNNotificationSoundName("adhan.mp3"))
    }

    if Bundle.main.path(forResource: "flutter_assets/assets/adhan/adhan", ofType: "mp3") != nil {
      return UNNotificationSound(named: UNNotificationSoundName("flutter_assets/assets/adhan/adhan.mp3"))
    }

    return .default
  }

  private func readInt64(for key: String) -> Int64 {
    guard let value = readObject(for: key) else { return 0 }
    if let intValue = value as? Int { return Int64(intValue) }
    if let int64Value = value as? Int64 { return int64Value }
    if let number = value as? NSNumber { return number.int64Value }
    if let string = value as? String, let parsed = Int64(string) { return parsed }
    return 0
  }

  private func readBool(for key: String, defaultValue: Bool) -> Bool {
    guard let value = readObject(for: key) else { return defaultValue }
    if let boolValue = value as? Bool { return boolValue }
    if let number = value as? NSNumber { return number.boolValue }
    if let string = value as? String { return NSString(string: string).boolValue }
    return defaultValue
  }

  private func readObject(for key: String) -> Any? {
    let defaults = UserDefaults.standard
    if let value = defaults.object(forKey: key) {
      return value
    }
    return defaults.object(forKey: "flutter.\(key)")
  }
}
