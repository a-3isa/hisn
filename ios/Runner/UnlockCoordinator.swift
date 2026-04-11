#if !HESN_NO_FAMILY_CONTROLS
import Foundation
import FamilyControls
import ManagedSettings
import UIKit

class UnlockCoordinator {
    private let flutterChannel: FlutterMethodChannel
    private let store = ManagedSettingsStore()
    private var reblockTimer: Timer?
    private var isUnlockInProgress = false
    private let notificationManager: NotificationManager
    
    // Suppression State
    var lastNotificationTime: TimeInterval = 0
    private let notificationSuppressionWindow: TimeInterval = 10.0
    private var suppressionCheckTimer: Timer?
    
    init(flutterChannel: FlutterMethodChannel, notificationManager: NotificationManager) {
        self.flutterChannel = flutterChannel
        self.notificationManager = notificationManager
        AppGroupManager.clearUnlockRequest() // Clear any stale requests on init
    }
    
    func startObserving() {
        print("UnlockCoordinator started observing")
        
        // Listen for App Group changes (UserDefaults)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(checkUnlockRequest),
            name: UserDefaults.didChangeNotification,
            object: nil
        )
        
        // Comment 2: Supplement with a reliable polling timer
        // This ensures we catch write events even if notifications are dropped
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.checkUnlockRequest()
        }
        
        // Also check immediately in case we missed one
        checkUnlockRequest()
        
        // Restore state if we were in middle of unlock
        restoreState()
        
        // Start deferred unlock check timer
        Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.checkDeferredUnlock()
        }
    }
    
    func restoreState() {
        print("[\(Date())] 🔄 Restoring unlock state (boot/relaunch)...")
        // Matches Android BootWorker behavior: restore shields and unlock state on boot/relaunch.
        // Prayer rescheduling is Android-only and not applicable to iOS.
        
        if let (bundleId, endTimestamp) = AppGroupManager.readUnlockState() {
            let now = Date().timeIntervalSince1970
            if endTimestamp > now {
                let remaining = endTimestamp - now
                print("Restoring active unlock for \(bundleId), remaining: \(remaining)s")
                startReblockTimer(duration: remaining, bundleId: bundleId)
            } else {
                print("Found expired unlock for \(bundleId), reapplying shields immediately")
                reapplyShield(bundleId: bundleId)
            }
        } else {
            // Safe guard: detect malformed values matching Android implementation
            let defaults = AppGroupManager.getUserDefaults()
            let hasBundle = defaults?.object(forKey: "unlock_active_bundle_id") != nil
            let hasTime = defaults?.object(forKey: "unlock_end_timestamp") != nil
            
            if hasBundle || hasTime {
                print("[\(Date())] ⚠️ Error reading unlock state: Malformed or partial data. Clearing AppGroup.")
                AppGroupManager.clearUnlockState()
            } else {
                print("[\(Date())] ✅ No active unlock state to restore (clean boot)")
            }
        }
    }
    
    // MARK: - Suppression Logic
    
    func shouldSuppressUnlock() -> Bool {
        // Check 1: App State (Background/Inactive)
        let appState = UIApplication.shared.applicationState
        if appState != .active {
            print("Suppression active: App in background/inactive (state: \(appState.rawValue))")
            return true
        }
        
        // Check 2: Recent Notification
        let timeSinceNotification = Date().timeIntervalSince1970 - lastNotificationTime
        if timeSinceNotification < notificationSuppressionWindow {
            print("Suppression active: Recent notification (\(String(format: "%.1f", timeSinceNotification))s ago)")
            return true
        }
        
        // Check 3: Screen Lock Proxy (Brightness)
        let isScreenOff = UIScreen.main.brightness == 0.0
        let isCaptured = UIScreen.main.isCaptured
        if isScreenOff {
            print("Suppression active: Screen appears off/locked (brightness: 0)")
            return true
        }
        
        if isCaptured {
            print("Suppression active: Screen is being captured/mirrored")
            return true
        }
        
        print("Suppression check passed: appState=\(appState.rawValue), recentNotif=\(String(format: "%.1f", timeSinceNotification))s, screenLocked=\(isScreenOff), captured=\(isCaptured)")
        return false
    }
    
    private func checkDeferredUnlock() {
        guard let (bundleId, timestamp) = AppGroupManager.readDeferredUnlock() else { return }
        
        let now = Date().timeIntervalSince1970
        // Expire after 30 seconds
        if now - timestamp > 30.0 {
            print("Deferred unlock expired for \(bundleId), clearing")
            AppGroupManager.clearDeferredUnlock()
            return
        }
        
        // Check if we can proceed now
        if !shouldSuppressUnlock() {
            print("Suppression cleared for deferred unlock: \(bundleId)")
            AppGroupManager.clearDeferredUnlock()
            executeUnlockFlow(bundleId: bundleId)
        } else {
            print("Deferred unlock still suppressed for \(bundleId)")
        }
    }
    
    @objc func checkUnlockRequest() {
        // Read from App Group
        guard let request = AppGroupManager.readUnlockRequest() else { return }
        
        if isUnlockInProgress {
            print("Unlock already in progress, skipping request")
            return
        }
        
        guard let bundleId = request["unlock_app_bundle_id"] as? String,
              let timestamp = request["unlock_timestamp"] as? Double else {
            return
        }
        
        // Validate timestamp (ignore if older than 5 seconds)
        if Date().timeIntervalSince1970 - timestamp > 5.0 {
            print("Ignoring stale unlock request (age: \(Date().timeIntervalSince1970 - timestamp)s)")
            AppGroupManager.clearUnlockRequest()
            return
        }
        
        print("Processing unlock request for: \(bundleId)")
        
        // Execute flow
        executeUnlockFlow(bundleId: bundleId)
    }
    
    private func executeUnlockFlow(bundleId: String) {
        // Check suppression before proceeding
        if shouldSuppressUnlock() {
             print("[\(Date())] ⏸️ Unlock suppressed, deferring request")
             AppGroupManager.writeDeferredUnlock(bundleId: bundleId, timestamp: Date().timeIntervalSince1970)
             AppGroupManager.clearUnlockRequest() // Clear the immediate request as it's now deferred
             return
        }

        isUnlockInProgress = true
        
        // Clear the request flag immediately so we don't process it again
        AppGroupManager.clearUnlockRequest()
        
        // Step 1: Tell Flutter to increment progress (with retry)
        attemptIncrementAyahProgress(retries: 3) { [weak self] success in
            guard let self = self else { return }
            
            if success {
                self.proceedWithUnlock(bundleId: bundleId)
            } else {
                print("[\(Date())] ❌ Flutter failed to increment ayah after retries, aborting unlock")
                AppGroupManager.clearUnlockRequest()
                self.isUnlockInProgress = false
            }
        }
    }

    private func attemptIncrementAyahProgress(retries: Int, completion: @escaping (Bool) -> Void) {
        print("[\(Date())] Step 1: Incrementing Ayah Progress (Attempts remaining: \(retries))")
        flutterChannel.invokeMethod("incrementAyahProgress", arguments: nil) { [weak self] result in
            guard let self = self else { return }
            
            if let success = result as? Bool, success {
                print("[\(Date())] ✅ Flutter increment succeeded")
                completion(true)
            } else {
                if retries > 0 {
                    print("[\(Date())] ⚠️ Flutter failed or returned false (result: \(String(describing: result))), retrying in 0.5s...")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        self.attemptIncrementAyahProgress(retries: retries - 1, completion: completion)
                    }
                } else {
                    completion(false)
                }
            }
        }
    }
    
    private func proceedWithUnlock(bundleId: String) {
        // Read ayah data and validate for Quran content
        let ayahData = AppGroupManager.readAyahData()
        
        // Construct payload matching Android
        var userInfo: [String: Any] = [:]
        
        // Comment 2: Only add surahId/ayahNum to userInfo when they are greater than zero
        if let surahId = ayahData?["ayah_surah_id"] as? Int, surahId > 0 { 
            userInfo["surahId"] = surahId 
        }
        if let ayahNum = ayahData?["ayah_ayah_num"] as? Int, ayahNum > 0 { 
            userInfo["ayahNum"] = ayahNum 
        }
        if let cat = ayahData?["ayah_category_name"] as? String { userInfo["categoryName"] = cat }
        
        // Comment 2: Ensure adhkarId is included only when >0
        if let adhkarId = ayahData?["ayah_adhkar_id"] as? Int, adhkarId > 0 { 
            userInfo["adhkarId"] = adhkarId 
        }
        
        // Ensure contentType matches Android's exact values ("quran" or "hisn")
        if let type = ayahData?["content_type"] as? String {
            if type == "supplication" || type == "adhkar" {
                userInfo["contentType"] = "hisn"
            } else {
                userInfo["contentType"] = type
            }
        } else {
            // Infer if missing
            if userInfo["surahId"] != nil { userInfo["contentType"] = "quran" }
            else { userInfo["contentType"] = "hisn" }
        }
        
        // Comment 2: If both surahId and ayahNum are missing/zero and contentType is quran, abort navigation
        if userInfo["contentType"] as? String == "quran" && 
           (userInfo["surahId"] == nil && userInfo["ayahNum"] == nil) {
            print("[\(Date())] ❌ Abort: contentType is 'quran' but surahId and ayahNum are both missing or zero. Re-syncing ayah data before retrying.")
            // Re-run/sync ayah data (signal to Flutter to reload)
            self.flutterChannel.invokeMethod("syncAyahData", arguments: nil) { [weak self] result in
                print("[\(Date())] Ayah data sync requested, unlock will retry on next unlock request.")
            }
            self.isUnlockInProgress = false
            return
        }
        
        // Step 2: Unblock app
        print("[\(Date())] Step 2: Temporarily removing shield for \(bundleId)")
        let unshieldSuccess = self.unshieldApp(bundleId: bundleId)
        if !unshieldSuccess {
            print("[\(Date())] ❌ Unshielding failed, aborting unlock flow")
            self.isUnlockInProgress = false
            return
        }
        
        // Step 3: Schedule Reflection Notification (NotificationManager handles navigation on tap)
        print("[\(Date())] Step 3: Fetching notification payload from Flutter")
        
        self.flutterChannel.invokeMethod("getNotificationPayload", arguments: nil) { [weak self] result in
            guard let self = self else { return }

            let isArabic = Locale.current.languageCode == "ar"
            var title = isArabic ? "خذ لحظة تذكّر" : "Time for a moment"
            var body = isArabic ? "اقرأ آية ثم تابع استخدام التطبيق" : "Read an Ayah to continue using your app"
            var finalUserInfo = userInfo
            
            if let dict = result as? [String: Any] {
                if let t = dict["title"] as? String { title = t }
                if let b = dict["body"] as? String { body = b }
                
                // Merge content keys if present in payload (overwriting defaults)
                for (key, value) in dict {
                    if key == "title" || key == "body" { continue }
                    
                    // Comment 1: Do not overwrite Int fields with Strings. Prefer Ints.
                    if key == "surahId" || key == "ayahNum" || key == "adhkarId" {
                        if let intVal = value as? Int {
                            finalUserInfo[key] = intVal
                        } else if let strVal = value as? String, let intVal = Int(strVal) {
                            finalUserInfo[key] = intVal
                        }
                        // If parsing fails, keep the original Int value in finalUserInfo
                    } else {
                         finalUserInfo[key] = value
                    }
                }
            }
            
            print("[\(Date())] Scheduling notification with title: \(title)")
            self.notificationManager.scheduleNotification(
                title: title,
                body: body,
                userInfo: finalUserInfo,
                delay: 1.0 // 1s delay to allow app switch
            )
        }
        
        // Step 4: Start Reblock Timer
        let duration = Double(AppGroupManager.readUnlockDuration())
        print("[\(Date())] Step 4: Starting reblock timer for \(duration) seconds")
        self.startReblockTimer(duration: duration, bundleId: bundleId)
        
        // Step 5: Save State
        let endTimestamp = Date().timeIntervalSince1970 + duration
        AppGroupManager.writeUnlockState(activeBundleId: bundleId, endTimestamp: endTimestamp)
        
        self.isUnlockInProgress = false
    }
    
    private func unshieldApp(bundleId: String) -> Bool {
        // Comment 1: Resolve token strictly from saved selection. Abort if selection is missing or bundleId not present.
        // Only remove the matching token set for the requested bundle when it exists.
        
        guard let currentSelection = ScreenTimeService.shared.loadBlockedApps() else {
            print("[Error] No blocked apps selection found. Cannot unshield \(bundleId). Aborting unlock and leaving shields unchanged.")
            return false
        }
        
        // Attempt to find the token for the requested bundleId
        let app = Application(bundleIdentifier: bundleId)
        guard let token = app.token, currentSelection.applicationTokens.contains(token) else {
            print("[Error] Token for \(bundleId) not found in blocked apps selection. Aborting unlock and leaving shields unchanged.")
            return false
        }
        
        // Token found in selection. Remove only this token from shields.
        print("Found token for \(bundleId). Removing shield for this app only.")
        var newTokens = currentSelection.applicationTokens
        newTokens.remove(token)
        
        store.shield.applications = newTokens
        // Keep other shield categories as they are
        store.shield.webDomains = currentSelection.webDomainTokens
        store.shield.applicationCategories = ShieldSettings.ActivityCategoryPolicy.specific(currentSelection.categoryTokens)
        return true
    }
    
    private func performNavigation(userInfo: [String: Any], retries: Int = 3) {
        self.flutterChannel.invokeMethod("navigateToContent", arguments: userInfo) { result in
             if let error = result as? FlutterError {
                 print("[\(Date())] Navigation failed: \(error.message ?? "Unknown error")")
                 if retries > 0 {
                     DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                         self.performNavigation(userInfo: userInfo, retries: retries - 1)
                     }
                 }
             } else {
                 print("[\(Date())] Navigation invoked successfully")
             }
        }
    }

    private func reapplyShield(bundleId: String) {
        print("Re-applying shields...")
        // Clear any store.shield state set by unshieldApp so apps are not left
        // blocked after an unlock cycle in notification-only mode.
        store.shield.applications = nil
        store.shield.webDomains = nil
        store.shield.applicationCategories = nil
        ScreenTimeService.shared.restoreShieldsOnLaunch()
        AppGroupManager.clearUnlockState()
    }
    
    private func startReblockTimer(duration: TimeInterval, bundleId: String) {
        reblockTimer?.invalidate()
        reblockTimer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
            self?.reapplyShield(bundleId: bundleId)
        }
    }
}
#endif
