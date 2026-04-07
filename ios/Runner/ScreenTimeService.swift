#if !HESN_NO_FAMILY_CONTROLS
import DeviceActivity
import Foundation
import FamilyControls
import ManagedSettings
import os.log

private let deviceActivityName = DeviceActivityName("hesn_blocked_apps")
private let deviceActivityEventName = DeviceActivityEvent.Name("blocked_app_threshold")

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
            // Notification-only mode: do NOT set store.shield.applications so user can open monitored apps freely
            // store.shield.applications = selection.applicationTokens  // Removed: no overlay
            // store.shield.webDomains = selection.webDomainTokens
            os_log("Restored blocked bundle IDs for %d apps (notification-only mode)", log: logger, type: .info, selection.applicationTokens.count)
            startDeviceActivityMonitoring(selection: selection)
        } else {
            os_log("No saved shields to restore", log: logger, type: .info)
            stopDeviceActivityMonitoring()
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

    // T006: Start DeviceActivity monitoring so eventDidReachThreshold fires in DeviceActivityMonitor extension
    func startDeviceActivityMonitoring(selection: FamilyActivitySelection) {
        guard !selection.applicationTokens.isEmpty else {
            os_log("Skipping DeviceActivity monitoring: empty token selection", log: logger, type: .info)
            stopDeviceActivityMonitoring()
            return
        }
        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: 0, minute: 0),
            intervalEnd: DateComponents(hour: 23, minute: 59),
            repeats: true
        )
        let event = DeviceActivityEvent(
            applications: selection.applicationTokens,
            threshold: DateComponents(second: 1)
        )
        let center = DeviceActivityCenter()
        do {
            try center.startMonitoring(deviceActivityName, during: schedule, events: [deviceActivityEventName: event])
            os_log(
                "Started DeviceActivity monitoring for %d apps (event=%{public}@ activity=%{public}@)",
                log: logger,
                type: .info,
                selection.applicationTokens.count,
                "\(deviceActivityEventName.rawValue)",
                "\(deviceActivityName.rawValue)"
            )
        } catch {
            os_log("Failed to start DeviceActivity monitoring: %{public}@", log: logger, type: .error, error.localizedDescription)
        }
    }

    func stopDeviceActivityMonitoring() {
        let center = DeviceActivityCenter()
        center.stopMonitoring([deviceActivityName])
        os_log("Stopped DeviceActivity monitoring", log: logger, type: .info)
    }
}
#endif
