#if !HESN_NO_FAMILY_CONTROLS
import Foundation
import FamilyControls
import ManagedSettings
import os.log

class ScreenTimeService {
    static let shared = ScreenTimeService()
    
    private let store = ManagedSettingsStore()
    private let logger = OSLog(subsystem: "com.ahmed.hisn", category: "ScreenTimeService")
    
    // Key for storing selection in App Group
    private let BLOCKED_APPS_KEY = "blocked_apps_tokens"
    
    func saveBlockedApps(selection: FamilyActivitySelection) {
        let defaults = AppGroupManager.getUserDefaults()
        do {
            let data = try PropertyListEncoder().encode(selection)
            defaults?.set(data, forKey: BLOCKED_APPS_KEY)
            os_log("Saved blocked apps selection to App Group", log: logger, type: .info)
        } catch {
            os_log("Failed to save blocked apps: %{public}@", log: logger, type: .error, error.localizedDescription)
        }
    }
    
    func loadBlockedApps() -> FamilyActivitySelection? {
        let defaults = AppGroupManager.getUserDefaults()
        guard let data = defaults?.data(forKey: BLOCKED_APPS_KEY) else { return nil }
        do {
            return try PropertyListDecoder().decode(FamilyActivitySelection.self, from: data)
        } catch {
            os_log("Failed to load blocked apps: %{public}@", log: logger, type: .error, error.localizedDescription)
            return nil
        }
    }
    
    func clearBlockedApps() {
        let defaults = AppGroupManager.getUserDefaults()
        defaults?.removeObject(forKey: BLOCKED_APPS_KEY)
        os_log("Cleared blocked apps selection", log: logger, type: .info)
    }
    
    func restoreShieldsOnLaunch() {
        os_log("Restoring shields on launch...", log: logger, type: .info)
        if let selection = loadBlockedApps() {
            // T004/T011: Write blocked bundle IDs to App Group for DeviceActivityMonitor
            var bundleIds: [String] = []
            for token in selection.applicationTokens {
                if let bundleId = Application(token: token).bundleIdentifier {
                    bundleIds.append(bundleId)
                }
            }
            AppGroupManager.writeBlockedBundleIds(bundleIds)
            // Re-apply shields
            store.shield.applications = selection.applicationTokens
            store.shield.webDomains = selection.webDomainTokens
            os_log("Restored shields for %d apps", log: logger, type: .info, selection.applicationTokens.count)
        } else {
            os_log("No saved shields to restore", log: logger, type: .info)
        }
        
        // Also check if we were in the middle of an unlock and it expired
        if let (bundleId, endTimestamp) = AppGroupManager.readUnlockState() {
            if Date().timeIntervalSince1970 > endTimestamp {
                // Expired, ensure it is re-blocked (which the restore above probably did, but good to be sure)
                os_log("Found expired unlock state for %{public}@. Shields already restored.", log: logger, type: .info, bundleId)
                AppGroupManager.clearUnlockState()
            } else {
                // Still valid, we should probably resume the timer?
                // UnlockCoordinator will handle resuming the timer logic.
                os_log("Found active unlock state for %{public}@, remaining: %f", log: logger, type: .info, bundleId, endTimestamp - Date().timeIntervalSince1970)
            }
        }
    }
}
#endif
