import Flutter
import UIKit
import CoreLocation
import UserNotifications
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, CLLocationManagerDelegate {

#if !HESN_NO_FAMILY_CONTROLS
  var screenTimeManager: ScreenTimeManager?
  var unlockCoordinator: UnlockCoordinator?
#endif
  var notificationManager: NotificationManager?
  private var statsChannel: FlutterMethodChannel?
  private var contentSchedulingBgTask: UIBackgroundTaskIdentifier = .invalid
  private let prayerNotificationScheduler = PrayerNotificationScheduler()

  private var locationManager: CLLocationManager?
  private var locationPermissionResult: FlutterResult?
  private var pendingLocationResult: FlutterResult?
  private let healthCheckPushType = "health_check"
  private let serviceHealthLastFcmMsKey = "service_health_last_fcm_ms"
  private let serviceHealthFcmSuccessCountKey = "service_health_fcm_success_count"
  private let serviceHealthFcmFailureCountKey = "service_health_fcm_failure_count"
  private let serviceHealthLastFcmTypeKey = "service_health_last_fcm_type"
  private let serviceHealthLastFcmMessageIdKey = "service_health_last_fcm_message_id"
  private let serviceHealthConsecutiveFailuresKey = "service_health_consecutive_failures"
  private let serviceHealthFirstConsecutiveFailureMsKey = "service_health_first_consecutive_failure_ms"
  private let serviceHealthLastReviveSignalMsKey = "service_health_last_revive_signal_ms"
  private let reviveSignalEndpointKey = "flutter.revive_signal_endpoint"
  private let reviveSignalBearerKey = "flutter.revive_signal_bearer"
  private let reviveSignalSecretKey = "flutter.revive_signal_secret"
  private let defaultReviveSignalEndpoint =
    "https://us-central1-hisn-5b20c.cloudfunctions.net/reviveApi/v1/revive/signals"
  private let appFailureThreshold = 3
  private let appFailureWindowSeconds = 5 * 60
  private let reviveSignalCooldownMs = 5 * 60 * 1000

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

#if !HESN_NO_FAMILY_CONTROLS
    ScreenTimeService.shared.restoreShieldsOnLaunch()
#endif

    // Use FlutterPluginRegistry to obtain the binary messenger instead of accessing
    // window.rootViewController, which will not be set in didFinishLaunchingWithOptions
    // after the UIScene lifecycle migration (flutter.dev/to/uiscene-migration).
    let messenger = self.registrar(forPlugin: "HisnNativeChannels")!.messenger()

    let iosShieldChannel = FlutterMethodChannel(
      name: "com.ahmed.app/ios_shield",
      binaryMessenger: messenger
    )

    let contentNotificationChannel = FlutterMethodChannel(
      name: "com.ahmed.app/content_notification",
      binaryMessenger: messenger
    )

    let prayerChannel = FlutterMethodChannel(
      name: "com.ahmed.app/prayer",
      binaryMessenger: messenger
    )

    let statsChannel = FlutterMethodChannel(
      name: "com.ahmed.app/stats",
      binaryMessenger: messenger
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
                let interruptionIntervalMinutes = args["interruptionIntervalMinutes"] as? Int ?? 0
                AppGroupManager.writeContentNotification(
                    title: title, body: body, userInfo: userInfo,
                    intervalMinutes: intervalMinutes, lastDismissTime: Int64(lastDismissTime),
                    showDuringUsage: showDuringUsage,
                    interruptionIntervalMinutes: interruptionIntervalMinutes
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
            let interruptionIntervalMinutes = args["interruptionIntervalMinutes"] as? Int ?? 0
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
                showDuringUsage: showDuringUsage,
                interruptionIntervalMinutes: interruptionIntervalMinutes
            )
            result(nil)
        } else if call.method == "scheduleContentNotificationBatch" {
            guard let args = call.arguments as? [String: Any],
                  let items = args["items"] as? [[String: Any]] else {
                result(FlutterError(code: "INVALID_ARGS", message: "items required", details: nil))
                return
            }
            if let allowed = args["allowedTypes"] as? [String] {
                AppGroupManager.writeAllowedContentTypes(allowed)
            }
            // Persist the soonest item to the App Group so cold-start / silent-push
            // replay still has a current payload once the batch is exhausted.
            if let first = items.first,
               let title = first["title"] as? String,
               let body = first["body"] as? String,
               let intervalMinutes = args["intervalMinutes"] as? Int {
                let userInfo = (first["userInfo"] as? [String: Any]) ?? ["type": "content_reminder"]
                let lastDismissTime = (args["lastDismissTime"] as? Int) ?? 0
                let interruptionIntervalMinutes = args["interruptionIntervalMinutes"] as? Int ?? 0
                AppGroupManager.writeContentNotification(
                    title: title, body: body, userInfo: userInfo,
                    intervalMinutes: intervalMinutes, lastDismissTime: Int64(lastDismissTime),
                    showDuringUsage: args["showDuringUsage"] as? Bool ?? false,
                    interruptionIntervalMinutes: interruptionIntervalMinutes
                )
            }
            notifManager.scheduleContentNotificationBatch(items: items) { [weak self] in
                self?.endContentSchedulingBackgroundTask()
            }
            result(nil)
        } else if call.method == "setAllowedContentTypes" {
            if let allowed = (call.arguments as? [String: Any])?["allowedTypes"] as? [String] {
                AppGroupManager.writeAllowedContentTypes(allowed)
            }
            result(nil)
        } else {
            result(FlutterMethodNotImplemented)
        }
    }

    UNUserNotificationCenter.current().delegate = self
    // Defer scheduling until authorization is resolved so first cold launch does not
    // schedule before the permission grant lands (both schedulers guard on auth status).
    notifManager.requestPermission { [weak self] granted in
      guard let self = self, granted else { return }
      self.prayerNotificationScheduler.schedulePrayerNotifications()
      self.scheduleContentNotificationFromAppGroupIfEligible(notificationManager: notifManager)
    }
    _ = processQueuedStatsEvents(notifyFlutter: false)

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func applicationDidEnterBackground(_ application: UIApplication) {
    // Hold a short background assertion so the Flutter pause handler has time to
    // build and schedule the full content-notification batch (DB reads per item)
    // before iOS suspends the app. Ended in the batch channel completion.
    beginContentSchedulingBackgroundTask()
    super.applicationDidEnterBackground(application)
  }

  private func beginContentSchedulingBackgroundTask() {
    endContentSchedulingBackgroundTask()
    contentSchedulingBgTask = UIApplication.shared.beginBackgroundTask(
      withName: "HesnContentBatchScheduling"
    ) { [weak self] in
      self?.endContentSchedulingBackgroundTask()
    }
  }

  private func endContentSchedulingBackgroundTask() {
    if contentSchedulingBgTask != .invalid {
      UIApplication.shared.endBackgroundTask(contentSchedulingBgTask)
      contentSchedulingBgTask = .invalid
    }
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    // Cancel any pending content/during-usage reminders so they don't fire
    // while the app is in the foreground.  The Flutter resume handler clears
    // the "showing" flag so the next background cycle will reschedule.
    // Clear queued content reminders (single + batch) so they don't surface as
    // banners while foreground; the next pause reschedules a fresh batch.
    notificationManager?.removePendingContentReminders()
    UNUserNotificationCenter.current().removePendingNotificationRequests(
      withIdentifiers: ["hesn_blocked_app_during_usage"]
    )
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
    // Respect current content-type settings; never replay a payload whose type the
    // user has since disabled (e.g. zekr after switching to Quran-only).
    if !AppGroupManager.isContentTypeAllowed(data.userInfo["contentType"] as? String) { return }
    let intervalMs = Int64(data.intervalMinutes) * 60 * 1000
    let crossTypeMinutes: Int = {
      if data.interruptionIntervalMinutes <= 0 || data.intervalMinutes <= 0 {
        return 0
      }
      return min(data.interruptionIntervalMinutes, data.intervalMinutes)
    }()
    let crossTypeIntervalMs = Int64(crossTypeMinutes) * 60 * 1000
    let now = Int64(Date().timeIntervalSince1970 * 1000)
    let elapsed = data.lastDismissTime > 0 ? max<Int64>(0, now - data.lastDismissTime) : intervalMs
    let remainingByDismissMs = max<Int64>(0, intervalMs - elapsed)
    let lastSurfaceShownAt = AppGroupManager.readLastContentSurfaceShownTime()
    let elapsedSinceSurface = lastSurfaceShownAt > 0 ? max<Int64>(0, now - lastSurfaceShownAt) : crossTypeIntervalMs
    let remainingByCrossTypeMs = crossTypeIntervalMs > 0
      ? max<Int64>(0, crossTypeIntervalMs - elapsedSinceSurface)
      : 0
    let remainingMs = max(remainingByDismissMs, remainingByCrossTypeMs)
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

  override func application(
    _ application: UIApplication,
    didReceiveRemoteNotification userInfo: [AnyHashable: Any],
    fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
  ) {
    let pushType = extractPushType(from: userInfo)
    guard pushType == healthCheckPushType else {
      super.application(
        application,
        didReceiveRemoteNotification: userInfo,
        fetchCompletionHandler: completionHandler
      )
      return
    }

    DispatchQueue.global(qos: .utility).async { [weak self] in
      guard let self = self else {
        completionHandler(.failed)
        return
      }
      let messageId = self.extractPushMessageId(from: userInfo)
      let success = self.handleHealthCheckSilentPush()
      self.recordFcmHealthResult(
        success: success,
        type: pushType,
        messageId: messageId
      )
      completionHandler(success ? .newData : .failed)
    }
  }

  private func handleHealthCheckSilentPush() -> Bool {
    var success = true
#if !HESN_NO_FAMILY_CONTROLS
    // iOS parity with Android "revive": re-assert monitoring/shields state.
    ScreenTimeService.shared.restoreShieldsOnLaunch()
#endif
    if let notifManager = notificationManager {
      scheduleContentNotificationFromAppGroupIfEligible(notificationManager: notifManager)
    } else {
      success = false
    }
    prayerNotificationScheduler.schedulePrayerNotifications()
    _ = processQueuedStatsEvents(notifyFlutter: false)
    return success
  }

  private func recordFcmHealthResult(
    success: Bool,
    type: String?,
    messageId: String?
  ) {
    let defaults = UserDefaults.standard
    let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
    defaults.set(nowMs, forKey: serviceHealthLastFcmMsKey)
    if let type {
      defaults.set(type, forKey: serviceHealthLastFcmTypeKey)
    }
    if let messageId, !messageId.isEmpty {
      defaults.set(messageId, forKey: serviceHealthLastFcmMessageIdKey)
    }
    let counterKey = success ? serviceHealthFcmSuccessCountKey : serviceHealthFcmFailureCountKey
    defaults.set(defaults.integer(forKey: counterKey) + 1, forKey: counterKey)

    if success {
      defaults.set(0, forKey: serviceHealthConsecutiveFailuresKey)
      defaults.set(0, forKey: serviceHealthFirstConsecutiveFailureMsKey)
      return
    }

    let nextConsecutiveFailures = defaults.integer(forKey: serviceHealthConsecutiveFailuresKey) + 1
    let firstFailureMs =
      defaults.integer(forKey: serviceHealthFirstConsecutiveFailureMsKey) > 0
      ? Int64(defaults.integer(forKey: serviceHealthFirstConsecutiveFailureMsKey))
      : nowMs

    defaults.set(nextConsecutiveFailures, forKey: serviceHealthConsecutiveFailuresKey)
    defaults.set(Int(firstFailureMs), forKey: serviceHealthFirstConsecutiveFailureMsKey)

    maybeEmitReviveFailureSignal(
      consecutiveFailures: nextConsecutiveFailures,
      firstFailureMs: firstFailureMs,
      nowMs: nowMs,
      sourceType: type ?? "health_check"
    )
  }

  private func maybeEmitReviveFailureSignal(
    consecutiveFailures: Int,
    firstFailureMs: Int64,
    nowMs: Int64,
    sourceType: String
  ) {
    guard consecutiveFailures >= appFailureThreshold else { return }
    let elapsedSeconds = Int((nowMs - firstFailureMs) / 1000)
    guard elapsedSeconds <= appFailureWindowSeconds else {
      UserDefaults.standard.set(1, forKey: serviceHealthConsecutiveFailuresKey)
      UserDefaults.standard.set(Int(nowMs), forKey: serviceHealthFirstConsecutiveFailureMsKey)
      return
    }

    let lastSignalMs = Int64(UserDefaults.standard.integer(forKey: serviceHealthLastReviveSignalMsKey))
    if lastSignalMs > 0 && nowMs - lastSignalMs < Int64(reviveSignalCooldownMs) {
      return
    }

    UserDefaults.standard.set(Int(nowMs), forKey: serviceHealthLastReviveSignalMsKey)
    emitReviveFailureSignal(
      consecutiveFailures: consecutiveFailures,
      failureWindowSeconds: max(1, elapsedSeconds),
      sourceType: sourceType
    )
  }

  private func emitReviveFailureSignal(
    consecutiveFailures: Int,
    failureWindowSeconds: Int,
    sourceType: String
  ) {
    let defaults = UserDefaults.standard
    let endpoint =
      defaults.string(forKey: reviveSignalEndpointKey) ?? defaultReviveSignalEndpoint
    guard let url = URL(string: endpoint) else { return }

    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    if let bearer = defaults.string(forKey: reviveSignalBearerKey), !bearer.isEmpty {
      request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")
    }
    if let secret = defaults.string(forKey: reviveSignalSecretKey), !secret.isEmpty {
      request.setValue(secret, forHTTPHeaderField: "x-revive-signal-secret")
    }

    let payload: [String: Any] = [
      "signalType": "app_failure_threshold",
      "observedAt": ISO8601DateFormatter().string(from: Date()),
      "source": "ios_\(sourceType)_health_analytics",
      "sustainedWindowSeconds": 30,
      "consecutiveFailures": consecutiveFailures,
      "failureWindowSeconds": failureWindowSeconds,
      "metadata": [
        "platform": "ios",
        "sourceType": sourceType,
      ],
    ]

    guard let body = try? JSONSerialization.data(withJSONObject: payload, options: []) else { return }
    request.httpBody = body

    URLSession.shared.dataTask(with: request) { _, response, error in
      if let error {
        print("Revive signal emit failed: \(error.localizedDescription)")
        return
      }
      if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
        print("Revive signal emit rejected with status: \(httpResponse.statusCode)")
      }
    }.resume()
  }

  private func extractPushType(from userInfo: [AnyHashable: Any]) -> String? {
    if let type = userInfo["type"] as? String {
      return type.lowercased()
    }

    if let data = userInfo["data"] as? [String: Any],
       let type = data["type"] as? String {
      return type.lowercased()
    }

    if let dataString = userInfo["data"] as? String,
       let data = dataString.data(using: .utf8),
       let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
       let type = parsed["type"] as? String {
      return type.lowercased()
    }

    return nil
  }

  private func extractPushMessageId(from userInfo: [AnyHashable: Any]) -> String? {
    if let id = userInfo["gcm.message_id"] as? String {
      return id
    }
    if let id = userInfo["message_id"] as? String {
      return id
    }
    if let id = userInfo["google.c.a.c_id"] as? String {
      return id
    }
    return nil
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
    case "syncWidgetData":
      if let args = call.arguments as? [String: Any] {
        let fajr = (args["fajr"] as? NSNumber)?.int64Value ?? 0
        let dhuhr = (args["dhuhr"] as? NSNumber)?.int64Value ?? 0
        let asr = (args["asr"] as? NSNumber)?.int64Value ?? 0
        let maghrib = (args["maghrib"] as? NSNumber)?.int64Value ?? 0
        let isha = (args["isha"] as? NSNumber)?.int64Value ?? 0
        let sunrise = (args["sunrise"] as? NSNumber)?.int64Value ?? 0
        let nextSunrise = (args["next_sunrise"] as? NSNumber)?.int64Value ?? sunrise
        let nextFajr = (args["next_fajr"] as? NSNumber)?.int64Value ?? fajr
        let nextDhuhr = (args["next_dhuhr"] as? NSNumber)?.int64Value ?? dhuhr
        let nextAsr = (args["next_asr"] as? NSNumber)?.int64Value ?? asr
        let nextMaghrib = (args["next_maghrib"] as? NSNumber)?.int64Value ?? maghrib
        let nextIsha = (args["next_isha"] as? NSNumber)?.int64Value ?? isha
        let language = args["language"] as? String ?? "ar"
        let enabled = args["enabled"] as? Bool ?? false
        AppGroupManager.writePrayerWidgetData(
          fajr: fajr, dhuhr: dhuhr, asr: asr, maghrib: maghrib, isha: isha,
          nextFajr: nextFajr, nextDhuhr: nextDhuhr, nextAsr: nextAsr, nextMaghrib: nextMaghrib, nextIsha: nextIsha,
          sunrise: sunrise, nextSunrise: nextSunrise,
          language: language, enabled: enabled
        )
        if #available(iOS 14.0, *) {
          WidgetCenter.shared.reloadAllTimelines()
        }
      }
      result(true)
    case "refreshPrayerWidget":
      if #available(iOS 14.0, *) {
        WidgetCenter.shared.reloadAllTimelines()
      }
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
    let displayNameEn: String
    let displayNameAr: String
    let storageKey: String
    let identifier: String
  }

  private let center = UNUserNotificationCenter.current()
  private let testIdentifier = "hesn_prayer_test"
  private let prayerCategoryIdentifier = "HESN_PRAYER_REMINDER"
  private let prayerEntries: [PrayerEntry] = [
    PrayerEntry(name: "fajr",    displayNameEn: "Fajr",    displayNameAr: "الفجر",   storageKey: "prayer_time_fajr",    identifier: "hesn_prayer_fajr"),
    PrayerEntry(name: "dhuhr",   displayNameEn: "Dhuhr",   displayNameAr: "الظهر",   storageKey: "prayer_time_dhuhr",   identifier: "hesn_prayer_dhuhr"),
    PrayerEntry(name: "asr",     displayNameEn: "Asr",     displayNameAr: "العصر",   storageKey: "prayer_time_asr",     identifier: "hesn_prayer_asr"),
    PrayerEntry(name: "maghrib", displayNameEn: "Maghrib", displayNameAr: "المغرب",  storageKey: "prayer_time_maghrib", identifier: "hesn_prayer_maghrib"),
    PrayerEntry(name: "isha",    displayNameEn: "Isha",    displayNameAr: "العشاء",  storageKey: "prayer_time_isha",    identifier: "hesn_prayer_isha"),
  ]

  private func isArabic() -> Bool {
    let defaults = UserDefaults.standard
    let lang = defaults.string(forKey: "app_language")
      ?? defaults.string(forKey: "flutter.app_language")
      ?? Locale.current.languageCode
      ?? "ar"
    return lang == "ar"
  }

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
      let arabic = self.isArabic()

      for prayer in self.prayerEntries {
        let timestamp = self.readInt64(for: prayer.storageKey)
        guard timestamp > nowMs else { continue }

        let fireDate = Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000.0)
        let dateComponents = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireDate)
        let prayerName = arabic ? prayer.displayNameAr : prayer.displayNameEn

        let content = UNMutableNotificationContent()
        content.title = arabic ? "وقت الصلاة" : "Prayer Time"
        content.body = arabic ? "حان وقت \(prayerName)" : "\(prayerName) time"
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
      let arabic = self.isArabic()
      let content = UNMutableNotificationContent()
      content.title = arabic ? "وقت الصلاة" : "Prayer Time"
      content.body = arabic ? "اختبار الأذان" : "Test Adhan"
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
    // adhan.mp3 is bundled in Runner's Copy Bundle Resources (Sounds/adhan.mp3).
    // UNNotificationSound looks in the app bundle root, so the file is accessible
    // by name only (no path prefix needed).
    return UNNotificationSound(named: UNNotificationSoundName("adhan.mp3"))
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
