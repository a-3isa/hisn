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
}
