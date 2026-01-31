import ManagedSettings
import DeviceActivity
import Foundation

// Local helper to ensure independent build
private struct AppGroupHelper {
    static let APP_GROUP_ID = "group.com.ahmed.hisn"
    
    static func getUserDefaults() -> UserDefaults? {
        return UserDefaults(suiteName: APP_GROUP_ID)
    }
    
    static func writeUnlockRequest(bundleId: String, timestamp: Double) {
        let defaults = getUserDefaults()
        defaults?.set(true, forKey: "unlock_requested")
        defaults?.set(bundleId, forKey: "unlock_app_bundle_id")
        defaults?.set(timestamp, forKey: "unlock_timestamp")
        print("ShieldAction: Wrote unlock request for \(bundleId)")
    }
}

// Shield Action Extension: Signal-Only Pattern
// 
// This extension ONLY signals user intent by writing to App Group storage.
// It does NOT:
// - Unblock apps (handled by UnlockCoordinator in main app)
// - Send notifications (handled by NotificationManager in main app)
// - Call Flutter (handled by UnlockCoordinator via MethodChannel)
// - Implement timers (handled by UnlockCoordinator)
//
// Flow:
// 1. User taps "I have read, proceed" → writes unlock_requested flag
// 2. Main app observes App Group changes → triggers unlock flow
// 3. UnlockCoordinator: increments ayah → unshields → notifies → re-blocks

class ShieldActionExtension: ShieldActionDelegate {
    
    override func handle(action: ShieldAction, for application: Application, token: ShieldActionToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        switch action {
        case .primaryButtonPressed:
            if let bundleId = application.bundleIdentifier {
                print("[\(Date())] ShieldAction: Primary button pressed for \(bundleId)")
                // Determine if we should unlock
                // We signal the main app to start unlock flow
                AppGroupHelper.writeUnlockRequest(bundleId: bundleId, timestamp: Date().timeIntervalSince1970)
                completionHandler(.close)
            } else {
                print("[\(Date())] ShieldAction: Primary button pressed but no bundleId found, deferring")
                completionHandler(.defer)
            }
        case .secondaryButtonPressed:
            completionHandler(.close)
        @unknown default:
            completionHandler(.close)
        }
    }
    
    override func handle(action: ShieldAction, for webDomain: WebDomain, token: ShieldActionToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        completionHandler(.close)
    }
    
    override func handle(action: ShieldAction, for category: ActivityCategory, token: ShieldActionToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
           completionHandler(.close)
    }
}
