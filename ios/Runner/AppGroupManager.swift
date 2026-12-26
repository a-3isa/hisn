import Foundation

class AppGroupManager {
    static let APP_GROUP_ID = "group.com.ahmed.hisn"
    
    static func getUserDefaults() -> UserDefaults? {
        return UserDefaults(suiteName: APP_GROUP_ID)
    }
    
    // MARK: - Ayah Data
    static func writeAyahData(text: String, reference: String, surahId: Int, ayahNum: Int, categoryName: String, contentType: String, adhkarId: Int) {
        let defaults = getUserDefaults()
        defaults?.set(text, forKey: "ayah_text")
        defaults?.set(reference, forKey: "ayah_reference")
        defaults?.set(surahId, forKey: "ayah_surah_id")
        defaults?.set(ayahNum, forKey: "ayah_ayah_num")
        defaults?.set(categoryName, forKey: "ayah_category_name")
        defaults?.set(contentType, forKey: "content_type")
        defaults?.set(adhkarId, forKey: "ayah_adhkar_id")
    }
    
    static func readAyahData() -> [String: Any]? {
        guard let defaults = getUserDefaults() else { return nil }
        
        var data: [String: Any] = [:]
        if let text = defaults.string(forKey: "ayah_text") { data["ayah_text"] = text }
        if let ref = defaults.string(forKey: "ayah_reference") { data["ayah_reference"] = ref }
        data["ayah_surah_id"] = defaults.integer(forKey: "ayah_surah_id")
        data["ayah_ayah_num"] = defaults.integer(forKey: "ayah_ayah_num")
        if let cat = defaults.string(forKey: "ayah_category_name") { data["ayah_category_name"] = cat }
        if let type = defaults.string(forKey: "content_type") { data["content_type"] = type }
        data["ayah_adhkar_id"] = defaults.integer(forKey: "ayah_adhkar_id")
        
        return data
    }
    
    // MARK: - Unlock Request
    static func writeUnlockRequest(bundleId: String, timestamp: Double) {
        let defaults = getUserDefaults()
        defaults?.set(true, forKey: "unlock_requested")
        defaults?.set(bundleId, forKey: "unlock_app_bundle_id")
        defaults?.set(timestamp, forKey: "unlock_timestamp")
    }
    
    static func readUnlockRequest() -> [String: Any]? {
        let defaults = getUserDefaults()
        guard let defaults = defaults, defaults.bool(forKey: "unlock_requested") else { return nil }
        
        var data: [String: Any] = [:]
        data["unlock_requested"] = true
        if let bundleId = defaults.string(forKey: "unlock_app_bundle_id") { data["unlock_app_bundle_id"] = bundleId }
        data["unlock_timestamp"] = defaults.double(forKey: "unlock_timestamp")
        
        return data
    }
    
    static func clearUnlockRequest() {
        let defaults = getUserDefaults()
        defaults?.removeObject(forKey: "unlock_requested")
        defaults?.removeObject(forKey: "unlock_app_bundle_id")
        defaults?.removeObject(forKey: "unlock_timestamp")
    }
    
    // MARK: - Deferred Unlock (Suppression)
    static func writeDeferredUnlock(bundleId: String, timestamp: Double) {
        let defaults = getUserDefaults()
        defaults?.set(bundleId, forKey: "deferred_unlock_bundle_id")
        defaults?.set(timestamp, forKey: "deferred_unlock_timestamp")
    }
    
    static func readDeferredUnlock() -> (String, Double)? {
        let defaults = getUserDefaults()
        guard let bundleId = defaults?.string(forKey: "deferred_unlock_bundle_id"),
              let timestamp = defaults?.double(forKey: "deferred_unlock_timestamp") else {
            return nil
        }
        return (bundleId, timestamp)
    }
    
    static func clearDeferredUnlock() {
        let defaults = getUserDefaults()
        defaults?.removeObject(forKey: "deferred_unlock_bundle_id")
        defaults?.removeObject(forKey: "deferred_unlock_timestamp")
    }
    
    // MARK: - Unlock Duration
    static func writeUnlockDuration(seconds: Int) {
        getUserDefaults()?.set(seconds, forKey: "unlock_duration_seconds")
    }
    
    static func readUnlockDuration() -> Int {
        // Default to 5 minutes (300 seconds) if not set
        let duration = getUserDefaults()?.integer(forKey: "unlock_duration_seconds") ?? 0
        return duration > 0 ? duration : 300
    }
    
    // MARK: - Persistence for Crash Recovery
    static func writeUnlockState(activeBundleId: String, endTimestamp: Double) {
        let defaults = getUserDefaults()
        defaults?.set(activeBundleId, forKey: "unlock_active_bundle_id")
        defaults?.set(endTimestamp, forKey: "unlock_end_timestamp")
    }
    
    static func readUnlockState() -> (String, Double)? {
        let defaults = getUserDefaults()
        guard let bundleId = defaults?.string(forKey: "unlock_active_bundle_id"),
              let endTimestamp = defaults?.double(forKey: "unlock_end_timestamp"),
              endTimestamp > 0 else {
            return nil
        }
        return (bundleId, endTimestamp)
    }
    
    static func clearUnlockState() {
        let defaults = getUserDefaults()
        defaults?.removeObject(forKey: "unlock_active_bundle_id")
        defaults?.removeObject(forKey: "unlock_end_timestamp")
    }

    // MARK: - Content Notification Schedule (T004, US2)
    // Shared with DeviceActivityMonitor extension and native pre-scheduling
    private static let KEY_CONTENT_TITLE = "content_notification_title"
    private static let KEY_CONTENT_BODY = "content_notification_body"
    private static let KEY_CONTENT_USERINFO = "content_notification_userinfo"
    private static let KEY_INTERVAL_MINUTES = "content_notification_interval_minutes"
    private static let KEY_INTERRUPTION_INTERVAL_MINUTES = "interruption_interval_minutes"
    private static let KEY_LAST_DISMISS_TIME = "content_notification_last_dismiss_time"
    private static let KEY_LAST_CONTENT_SURFACE_SHOWN_TIME = "last_content_surface_shown_time"
    private static let KEY_SHOW_DURING_USAGE = "show_during_usage"
    private static let KEY_BLOCKED_BUNDLE_IDS = "blocked_apps_bundle_ids"
    private static let KEY_STATS_EVENTS_QUEUE = "stats_events_queue"
    private static let KEY_ALLOWED_CONTENT_TYPES = "content_allowed_types"

    // MARK: - Allowed content types (settings guard)
    // Flutter writes the currently enabled content types ("quran" / "hisn") so the
    // native cold-start / silent-push replay never re-posts a stale payload whose
    // type the user has since disabled (e.g. zekr after switching to Quran-only).
    static func writeAllowedContentTypes(_ types: [String]) {
        getUserDefaults()?.set(types, forKey: KEY_ALLOWED_CONTENT_TYPES)
    }

    static func readAllowedContentTypes() -> [String] {
        getUserDefaults()?.stringArray(forKey: KEY_ALLOWED_CONTENT_TYPES) ?? []
    }

    /// Returns true when the type is permitted by current settings. If no
    /// constraint has been recorded yet, allow (fail-open for first launch).
    static func isContentTypeAllowed(_ type: String?) -> Bool {
        let allowed = readAllowedContentTypes()
        if allowed.isEmpty { return true }
        guard let type = type else { return true }
        return allowed.contains(type)
    }

    static func writeContentNotification(
        title: String,
        body: String,
        userInfo: [String: Any],
        intervalMinutes: Int,
        lastDismissTime: Int64,
        showDuringUsage: Bool = false,
        interruptionIntervalMinutes: Int = 0
    ) {
        let defaults = getUserDefaults()
        // Store verbatim; Flutter already applies the adhkar-only paren rule
        // (parity with Android, which keeps Quran text unmodified).
        defaults?.set(title, forKey: KEY_CONTENT_TITLE)
        defaults?.set(body, forKey: KEY_CONTENT_BODY)
        defaults?.set(try? JSONSerialization.data(withJSONObject: userInfo), forKey: KEY_CONTENT_USERINFO)
        defaults?.set(intervalMinutes, forKey: KEY_INTERVAL_MINUTES)
        defaults?.set(interruptionIntervalMinutes, forKey: KEY_INTERRUPTION_INTERVAL_MINUTES)
        defaults?.set(Int(lastDismissTime), forKey: KEY_LAST_DISMISS_TIME)
        defaults?.set(showDuringUsage, forKey: KEY_SHOW_DURING_USAGE)
    }

    static func readContentNotification() -> (title: String, body: String, userInfo: [String: Any], intervalMinutes: Int, interruptionIntervalMinutes: Int, lastDismissTime: Int64)? {
        guard let defaults = getUserDefaults() else { return nil }
        guard let title = defaults.string(forKey: KEY_CONTENT_TITLE),
              let body = defaults.string(forKey: KEY_CONTENT_BODY),
              let intervalMinutes = defaults.object(forKey: KEY_INTERVAL_MINUTES) as? Int,
              intervalMinutes > 0 else { return nil }
        let interruptionIntervalMinutes = defaults.object(forKey: KEY_INTERRUPTION_INTERVAL_MINUTES) as? Int ?? 0
        let lastDismissTime = Int64(defaults.integer(forKey: KEY_LAST_DISMISS_TIME))
        var userInfo: [String: Any] = ["type": "content_reminder"]
        if let data = defaults.data(forKey: KEY_CONTENT_USERINFO),
           let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            userInfo = parsed
        }
        return (title, body, userInfo, intervalMinutes, interruptionIntervalMinutes, lastDismissTime)
    }

    /// Mark content reminder notification as consumed (tap or dismiss).
    /// Updates last-dismiss timestamp and optionally clears stale payload so
    /// native surfaces do not replay the same content before Flutter refreshes.
    static func markContentNotificationConsumed(clearPayload: Bool = true) {
        guard let defaults = getUserDefaults() else { return }
        let nowMs = Int(Date().timeIntervalSince1970 * 1000)
        defaults.set(nowMs, forKey: KEY_LAST_DISMISS_TIME)
        if clearPayload {
            defaults.removeObject(forKey: KEY_CONTENT_TITLE)
            defaults.removeObject(forKey: KEY_CONTENT_BODY)
            defaults.removeObject(forKey: KEY_CONTENT_USERINFO)
        }
    }

    static func markContentSurfaceShown(at timestampMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) {
        getUserDefaults()?.set(Int(timestampMs), forKey: KEY_LAST_CONTENT_SURFACE_SHOWN_TIME)
    }

    static func readLastContentSurfaceShownTime() -> Int64 {
        Int64(getUserDefaults()?.integer(forKey: KEY_LAST_CONTENT_SURFACE_SHOWN_TIME) ?? 0)
    }

    static func writeBlockedBundleIds(_ bundleIds: [String]) {
        getUserDefaults()?.set(bundleIds, forKey: KEY_BLOCKED_BUNDLE_IDS)
    }

    static func readBlockedBundleIds() -> [String] {
        getUserDefaults()?.stringArray(forKey: KEY_BLOCKED_BUNDLE_IDS) ?? []
    }

    // MARK: - Prayer Widget Data
    static func writePrayerWidgetData(
        fajr: Int64, dhuhr: Int64, asr: Int64, maghrib: Int64, isha: Int64,
        nextFajr: Int64, nextDhuhr: Int64, nextAsr: Int64, nextMaghrib: Int64, nextIsha: Int64,
        sunrise: Int64, nextSunrise: Int64,
        language: String, enabled: Bool
    ) {
        guard let defaults = getUserDefaults() else { return }
        defaults.set(fajr, forKey: "widget_prayer_fajr")
        defaults.set(dhuhr, forKey: "widget_prayer_dhuhr")
        defaults.set(asr, forKey: "widget_prayer_asr")
        defaults.set(maghrib, forKey: "widget_prayer_maghrib")
        defaults.set(isha, forKey: "widget_prayer_isha")
        defaults.set(nextFajr, forKey: "widget_prayer_next_fajr")
        defaults.set(nextDhuhr, forKey: "widget_prayer_next_dhuhr")
        defaults.set(nextAsr, forKey: "widget_prayer_next_asr")
        defaults.set(nextMaghrib, forKey: "widget_prayer_next_maghrib")
        defaults.set(nextIsha, forKey: "widget_prayer_next_isha")
        defaults.set(sunrise, forKey: "widget_prayer_sunrise")
        defaults.set(nextSunrise, forKey: "widget_prayer_next_sunrise")
        defaults.set(language, forKey: "widget_prayer_language")
        defaults.set(enabled, forKey: "widget_prayer_enabled")
    }

    static func readPrayerWidgetData() -> [String: Any]? {
        guard let defaults = getUserDefaults() else { return nil }
        guard defaults.bool(forKey: "widget_prayer_enabled") else { return nil }
        let fajr = Int64(defaults.integer(forKey: "widget_prayer_fajr"))
        guard fajr > 0 else { return nil }
        return [
            "fajr": fajr,
            "dhuhr": Int64(defaults.integer(forKey: "widget_prayer_dhuhr")),
            "asr": Int64(defaults.integer(forKey: "widget_prayer_asr")),
            "maghrib": Int64(defaults.integer(forKey: "widget_prayer_maghrib")),
            "isha": Int64(defaults.integer(forKey: "widget_prayer_isha")),
            "language": defaults.string(forKey: "widget_prayer_language") ?? "ar",
            "enabled": true
        ]
    }

    // MARK: - Stats Event Queue (App Group)
    static func enqueueStatsEvent(
        type: String,
        userInfo: [String: Any] = [:],
        eventId: String = UUID().uuidString,
        occurredAtMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        guard let defaults = getUserDefaults() else { return }
        var queue = readStatsEventsQueue()

        var event: [String: Any] = [
            "event_id": eventId,
            "type": type,
            "occurred_at_ms": occurredAtMs,
        ]
        for (key, value) in userInfo {
            event[key] = value
        }

        queue.append(event)
        replaceStatsEventsQueue(queue, defaults: defaults)
    }

    static func readStatsEventsQueue() -> [[String: Any]] {
        guard let defaults = getUserDefaults(),
              let data = defaults.data(forKey: KEY_STATS_EVENTS_QUEUE),
              let parsed = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        return parsed
    }

    static func consumeStatsEventsQueue() -> [[String: Any]] {
        let queue = readStatsEventsQueue()
        getUserDefaults()?.removeObject(forKey: KEY_STATS_EVENTS_QUEUE)
        return queue
    }

    static func prependStatsEventsQueue(_ events: [[String: Any]]) {
        guard !events.isEmpty, let defaults = getUserDefaults() else { return }
        var queue = readStatsEventsQueue()
        queue.insert(contentsOf: events, at: 0)
        replaceStatsEventsQueue(queue, defaults: defaults)
    }

    private static func replaceStatsEventsQueue(_ events: [[String: Any]], defaults: UserDefaults) {
        if events.isEmpty {
            defaults.removeObject(forKey: KEY_STATS_EVENTS_QUEUE)
            return
        }
        if let data = try? JSONSerialization.data(withJSONObject: events, options: []) {
            defaults.set(data, forKey: KEY_STATS_EVENTS_QUEUE)
        }
    }
}
