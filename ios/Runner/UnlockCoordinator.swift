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
    }
    
    private func restoreState() {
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
        
        // Step 3: Direct Navigation (Aligned with Android)
        print("[\(Date())] Step 3: Triggering direct navigation")
        
        print("[\(Date())] Navigation Payload: \(userInfo)")
        
        // Activate scene to foreground the app and ensure navigation
        DispatchQueue.main.async {
            if UIApplication.shared.applicationState == .active {
                print("[\(Date())] App is active, navigating immediately")
                self.performNavigation(userInfo: userInfo)
            } else {
                let activity = NSUserActivity(activityType: "com.hisn.navigation.content")
                activity.userInfo = userInfo
                print("[\(Date())] Requesting scene session activation to foreground app")
                
                var navigationPerformed = false
                var observer: NSObjectProtocol?
                let timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: false) { _ in
                    if !navigationPerformed {
                        print("[\(Date())] Timeout: performing navigation")
                        self.performNavigation(userInfo: userInfo)
                        navigationPerformed = true
                    }
                }
                
                observer = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
                    if !navigationPerformed {
                        print("[\(Date())] App became active, performing navigation")
                        self?.performNavigation(userInfo: userInfo)
                        navigationPerformed = true
                        timer.invalidate()
                    }
                    if let observer = observer {
                        NotificationCenter.default.removeObserver(observer)
                    }
                }
                
                if #available(iOS 13.0, *) {
                    UIApplication.shared.requestSceneSessionActivation(nil, userActivity: activity, options: nil, errorHandler: { error in
                        print("[\(Date())] Scene activation failed: \(error.localizedDescription)")
                        if !navigationPerformed {
                            self.performNavigation(userInfo: userInfo)
                            navigationPerformed = true
                            timer.invalidate()
                            if let observer = observer {
                                NotificationCenter.default.removeObserver(observer)
                            }
                        }
                    })
                } else {
                    // If not available, perform navigation immediately
                    if !navigationPerformed {
                        self.performNavigation(userInfo: userInfo)
                        navigationPerformed = true
                        timer.invalidate()
                        if let observer = observer {
                            NotificationCenter.default.removeObserver(observer)
                        }
                    }
                }
            }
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
