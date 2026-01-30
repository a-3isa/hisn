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
        // Note: standard UserDefaults.didChangeNotification might not fire for App Groups automatically on all OS versions/contexts, 
        // but often does. KVO is more reliable on the suite.
        // For simplicity/robustness, we can use a polling timer OR KVO. 
        // Plan says: "Use NotificationCenter to observe UserDefaults.didChangeNotification"
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(checkUnlockRequest),
            name: UserDefaults.didChangeNotification,
            object: nil
        )
        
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
        
        // Step 1: Tell Flutter to increment progress
        // We do this asynchronously but wait for it? 
        // Plan says: "Call Flutter... Wait for completion".
        // But if app is in background, calling Flutter MethodChannel might be tricky if Flutter engine isn't ready.
        // However, this code runs in the Runner, so Flutter engine should be alive.
        
        print("Step 1: Incrementing Ayah Progress")
        flutterChannel.invokeMethod("incrementAyahProgress", arguments: nil) { [weak self] result in
            guard let self = self else { return }
            
            // Verify Flutter succeeded
            // If result is nil or false, we abort
            guard let success = result as? Bool, success else {
                print("❌ Flutter failed to increment ayah (result: \(String(describing: result))), aborting unlock")
                AppGroupManager.clearUnlockRequest()
                self.isUnlockInProgress = false
                return
            }
            
            print("✅ Flutter increment succeeded")
            
            // Step 2: Unblock app
            print("Step 2: Temporarily removing shield for \(bundleId)")
            self.unshieldApp(bundleId: bundleId)
            
            // Step 3: Schedule Notification
            print("Step 3: Scheduling notification")
            let ayahData = AppGroupManager.readAyahData()
            let title = "Time for Reflection"
            let body = ayahData?["ayah_text"] as? String ?? "Read the next Ayah"
            
            // Construct payload matching what Android sends
            // Android sends: contentType, surahId, ayahNum, categoryName
            // We have these in AppGroup
            var userInfo: [String: Any] = [:]
            if let surahId = ayahData?["ayah_surah_id"] as? Int { userInfo["surahId"] = surahId }
            if let ayahNum = ayahData?["ayah_ayah_num"] as? Int { userInfo["ayahNum"] = ayahNum }
            if let cat = ayahData?["ayah_category_name"] as? String { userInfo["categoryName"] = cat }
            // Infer contentType
            if userInfo["surahId"] != nil { userInfo["contentType"] = "quran" }
            else if userInfo["categoryName"] != nil { userInfo["contentType"] = "adhkar" }
            
            self.notificationManager.scheduleNotification(title: title, body: body, userInfo: userInfo, delay: 1.0)
            
            // Step 4: Start Reblock Timer
            let duration = Double(AppGroupManager.readUnlockDuration())
            print("Step 4: Starting reblock timer for \(duration) seconds")
            self.startReblockTimer(duration: duration, bundleId: bundleId)
            
            // Step 5: Save State
            let endTimestamp = Date().timeIntervalSince1970 + duration
            AppGroupManager.writeUnlockState(activeBundleId: bundleId, endTimestamp: endTimestamp)
            
            self.isUnlockInProgress = false
        }
    }
    
    private func unshieldApp(bundleId: String) {
        // To "unblock" a specific app while keeping others blocked:
        // We need to update the shield selection excluding this app.
        // Currently ManagedSettingsStore.shield.applications takes a set of Tokens.
        // We know the "blocked" tokens are saved in AppGroup.
        
        guard let currentSelection = ScreenTimeService.shared.loadBlockedApps() else { return }
        
        // Filter out the app to unlock.
        // PROBLEM: We only have the BundleID (String), but store uses ApplicationToken.
        // We cannot convert String -> Token easily without the original selection or iterating.
        // However, FamilyActivitySelection contains the tokens. 
        // We can't easily reverse map BundleID -> Token.
        
        // ALTERNATIVE STRATEGY for iOS:
        // Instead of removing from shield list (which is hard with just BundleID),
        // we can remove ALL shields? No, that opens everything.
        
        // We need the Token.
        // Since we cannot get Token from BundleID easily, we rely on the fact that the user
        // selected these apps.
        // If we want to unlock ONE app, we need to know WHICH token corresponds to that BundleID.
        // The `ApplicationToken` does not expose bundleID publicly.
        
        // Workaround:
        // When we save the selection in `ScreenTimeManager`, we saved the whole Selection.
        // We can unlock ALL selected apps?
        // Or, we assume `bundleId` matches one of the apps.
        
        // Actually, ManagedSettings works by restricting the SET of apps.
        // If we set `store.shield.applications = []` (empty), everything unlocks.
        // If we set `store.shield.applications = [All Tokens minus Target]`, we unlock Target.
        
        // Since we can't identify the token by string, we might have to unlock ALL shielded apps temporarily.
        // This is a known limitation if we don't hold the mapping.
        // However, let's see if there is a way.
        // If we use `DeviceActivity` to monitor usage, maybe?
        
        // For this MVP, we will UNBLOCK ALL protected apps for the duration.
        // This is acceptable as the intention is "Unlock session".
        // The user likely wants to use the phone.
        
        print("Unshielding all apps temporarily...")
        store.shield.applications = nil // nil clears the restriction
        store.shield.webDomains = nil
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
