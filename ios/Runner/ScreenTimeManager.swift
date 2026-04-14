#if !HESN_NO_FAMILY_CONTROLS
import Foundation
import FamilyControls
import ManagedSettings
import SwiftUI
import Flutter
import os.log

class ScreenTimeManager: NSObject, ObservableObject, UIAdaptivePresentationControllerDelegate {
    private let channel: FlutterMethodChannel
    private let logger = OSLog(subsystem: "com.ahmed.hisn", category: "ScreenTimeManager")
    @Published var selection = FamilyActivitySelection()
    
    init(channel: FlutterMethodChannel) {
        self.channel = channel
        super.init()
        startMonitoringAuthorization()
    }
    
    private func startMonitoringAuthorization() {
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.checkRevocation()
        }
    }
    
    private func checkRevocation() {
        if AuthorizationCenter.shared.authorizationStatus == .denied {
            os_log("Authorization revoked. Clearing shields.", log: logger, type: .info)
            let store = ManagedSettingsStore()
            if #available(iOS 16.0, *) {
                store.clearAllSettings()
            } else {
                store.shield.applications = nil
                store.shield.webDomains = nil
            }
            ScreenTimeService.shared.clearBlockedApps()
            channel.invokeMethod("authorizationRevoked", arguments: nil)
        }
    }
    
    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "checkAuthorizationStatus":
             checkAuthorizationStatus(result: result)
        case "requestScreenTimeAuthorization":
             requestAuthorization(result: result)
        case "presentAppPicker":
             presentAppPicker(result: result)
        case "applyShields":
            // Consuming bundleIds argument as strict validation
             guard let args = call.arguments as? [String: Any],
                   let bundleIds = args["bundleIds"] as? [String] else {
                 os_log("applyShields: Invalid args", log: logger, type: .error)
                 result(FlutterError(code: "INVALID_ARGS", message: "Missing bundleIds", details: nil))
                 return
             }

             // Empty list means "clear everything" — no saved selection required.
             // This handles the case where the user deselects all apps (or never
             // selected any) and we just need to stop monitoring and clear state.
             if bundleIds.isEmpty {
                 AppGroupManager.writeBlockedBundleIds([])
                 let store = ManagedSettingsStore()
                 store.shield.applications = nil
                 store.shield.webDomains = nil
                 ScreenTimeService.shared.clearBlockedApps()
                 ScreenTimeService.shared.stopDeviceActivityMonitoring()
                 result(nil)
                 return
             }

             // We can't easily filter tokens by bundleIds because tokens are opaque.
             // Fail fast if no saved selection exists — required for sentinel and token-mapping paths.
             guard let savedSelection = ScreenTimeService.shared.loadBlockedApps(),
                   !savedSelection.applicationTokens.isEmpty else {
                 os_log("applyShields: No saved tokens found.", log: logger, type: .error)
                 result(FlutterError(code: "NO_SELECTION", message: "No apps selected in Screen Time picker", details: nil))
                 return
             }

             // Sentinel: picker saved tokens but couldn't extract bundle IDs (standard iOS privacy).
             // Apply the full saved selection directly — no bundle-ID filtering needed.
             if bundleIds == ["__screen_time__"] {
                 AppGroupManager.writeBlockedBundleIds([])
                 ScreenTimeService.shared.startDeviceActivityMonitoring(selection: savedSelection)
                 result(nil)
                 return
             }

             // MAP TOKENS: We iterate all saved tokens and try to find matching bundle IDs.
             let allTokens = savedSelection.applicationTokens
             var matchedTokens = Set<ApplicationToken>()
             
             for token in allTokens {
                 if let bundleId = Application(token: token).bundleIdentifier {
                     if bundleIds.contains(bundleId) {
                         matchedTokens.insert(token)
                     }
                 }
             }
             
            let mappedBundleIds = matchedTokens.compactMap { Application(token: $0).bundleIdentifier }
            let missing = Array(Set(bundleIds).subtracting(mappedBundleIds))
            if matchedTokens.isEmpty {
                os_log("applyShields: MAPPING FAILED. Requested %d, found 0. Missing: %{public}@", log: logger, type: .error, bundleIds.count, missing.description)
                result(FlutterError(
                    code: "MAPPING_FAILED",
                    message: "No selected apps could be mapped to Family Controls tokens. Please re-select apps in the picker.",
                    details: [
                        "requested": bundleIds,
                        "mapped": mappedBundleIds,
                        "missing": missing
                    ]
                ))
                return
            }

            if !missing.isEmpty {
                os_log(
                    "applyShields: PARTIAL MAPPING. Requested %d, matched %d, missing %d",
                    log: logger,
                    type: .info,
                    bundleIds.count,
                    matchedTokens.count,
                    missing.count
                )
            }
             
             os_log("applyShields: Applying notification-only mode for %d apps (requested: %d)", log: logger, type: .info, matchedTokens.count, bundleIds.count)
             // T004/T011: Write blocked bundle IDs to App Group for DeviceActivityMonitor
            AppGroupManager.writeBlockedBundleIds(mappedBundleIds)
             // Notification-only mode: do NOT set store.shield.applications so user can open monitored apps freely
             // let store = ManagedSettingsStore()
             // store.shield.applications = matchedTokens  // Removed: no overlay, only content notifications

             // Persist the NEW selection so restoreShieldsOnLaunch works correctly
             var newSelection = FamilyActivitySelection()
             newSelection.applicationTokens = matchedTokens
             ScreenTimeService.shared.saveBlockedApps(selection: newSelection)
             ScreenTimeService.shared.startDeviceActivityMonitoring(selection: newSelection)

             result(nil)
        case "removeShields":
            let store = ManagedSettingsStore()
            if #available(iOS 16.0, *) {
                store.clearAllSettings()
            } else {
                store.shield.applications = nil
                store.shield.webDomains = nil
            }
            AppGroupManager.writeBlockedBundleIds([])
            ScreenTimeService.shared.clearBlockedApps()
            ScreenTimeService.shared.stopDeviceActivityMonitoring()
            result(nil)
        case "syncAyahDataToAppGroup":
            // T016: Retained for UnlockCoordinator; ShieldConfiguration overlay consumer removed
            if let args = call.arguments as? [String: Any],
               let text = args["ayah_text"] as? String,
               let ref = args["ayah_reference"] as? String,
               let surahId = args["ayah_surah_id"] as? Int,
               let ayahNum = args["ayah_ayah_num"] as? Int,
               let cat = args["ayah_category_name"] as? String {
                let contentType = args["content_type"] as? String ?? "quran"
                let adhkarId = args["ayah_adhkar_id"] as? Int ?? 0
                AppGroupManager.writeAyahData(text: text, reference: ref, surahId: surahId, ayahNum: ayahNum, categoryName: cat, contentType: contentType, adhkarId: adhkarId)
                result(nil)
            } else {
                result(FlutterError(code: "INVALID_ARGS", message: "Missing arguments", details: nil))
            }
        case "syncUnlockDuration":
            if let args = call.arguments as? [String: Any],
               let seconds = args["seconds"] as? Int {
                AppGroupManager.writeUnlockDuration(seconds: seconds)
                result(nil)
            } else {
                result(FlutterError(code: "INVALID_ARGS", message: "Missing arguments", details: nil))
            }
        case "getCurrentAyahData":
             if let data = AppGroupManager.readAyahData() {
                 result(data)
             } else {
                 result(nil)
             }
        default:
            result(FlutterMethodNotImplemented)
        }
    }
    
    private func checkAuthorizationStatus(result: @escaping FlutterResult) {
        let status = AuthorizationCenter.shared.authorizationStatus
        switch status {
        case .notDetermined:
            result("notDetermined")
        case .denied:
            result("denied")
        case .approved:
            result("approved")
        @unknown default:
            result("unknown")
        }
    }

    private func requestAuthorization(result: @escaping FlutterResult) {
        Task {
            do {
                if #available(iOS 16.0, *) {
                    try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
                    await MainActor.run { result(true) }
                } else {
                    await MainActor.run {
                        result(FlutterError(code: "UNSUPPORTED", message: "Screen Time authorization requires iOS 16 or later", details: nil))
                    }
                }
            } catch {
                os_log("Screen Time Authorization Failed: %{public}@", log: logger, type: .error, error.localizedDescription)
                await MainActor.run { result(false) }
            }
        }
    }
    
    // MARK: - App Picker Presentation
    private var pickerCallback: FlutterResult?
    
    private func presentAppPicker(result: @escaping FlutterResult) {
        self.pickerCallback = result
        
        // Load existing selection
        if let saved = ScreenTimeService.shared.loadBlockedApps() {
            self.selection = saved
        } else {
            self.selection = FamilyActivitySelection()
        }
        
        // Find root view controller via UIWindowScene
        let windowScene = UIApplication.shared.connectedScenes
            .first(where: { $0.activationState == .foregroundActive && $0 is UIWindowScene }) as? UIWindowScene
        
        guard let window = windowScene?.windows.first(where: { $0.isKeyWindow }),
              let controller = window.rootViewController else {
            result(FlutterError(code: "NO_VIEW", message: "No active window or root view controller", details: nil))
            return
        }
        
        // Create hosting controller with picker (Binding from @Published)
        let selectionBinding = Binding<FamilyActivitySelection>(
            get: { [weak self] in self?.selection ?? FamilyActivitySelection() },
            set: { [weak self] newValue in self?.selection = newValue }
        )
        let pickerStarts = AppPickerView(selection: selectionBinding, onDismiss: { [weak self] newSelection in
            self?.handlePickerDismiss(newSelection)
        })
        let hostingController = UIHostingController(rootView: pickerStarts)
        hostingController.modalPresentationStyle = UIModalPresentationStyle.formSheet
        
        hostingController.presentationController?.delegate = self
        
        DispatchQueue.main.async {
            controller.present(hostingController, animated: true, completion: nil)
        }
    }
    
    // Handle dismissal via drag or cancel without "Done"
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        if let callback = self.pickerCallback {
            callback(FlutterError(code: "CANCELLED", message: "Picker dismissed", details: nil))
            self.pickerCallback = nil
        }
    }
    
    private func handlePickerDismiss(_ newSelection: FamilyActivitySelection) {
        // Save selection tokens
        ScreenTimeService.shared.saveBlockedApps(selection: newSelection)

        if newSelection.applicationTokens.isEmpty {
            // User tapped Done without selecting anything
            self.pickerCallback?([String]())
        } else {
            // Try to extract bundle IDs (works in supervised/enterprise environments).
            // On standard iOS devices Apple's privacy model returns nil for all tokens,
            // so we fall back to a sentinel that tells Flutter "a saved selection exists".
            var extractedIds: [String] = []
            for token in newSelection.applicationTokens {
                if let bundleId = Application(token: token).bundleIdentifier {
                    extractedIds.append(bundleId)
                }
            }
            self.pickerCallback?(extractedIds.isEmpty ? ["__screen_time__"] : extractedIds)
        }
        self.pickerCallback = nil
    }
}

// SwiftUI Wrapper for FamilyActivityPicker
struct AppPickerView: View {
    @Binding var selection: FamilyActivitySelection
    var onDismiss: (FamilyActivitySelection) -> Void
    @Environment(\.presentationMode) var presentationMode
    
    var body: some View {
        NavigationView {
            FamilyActivityPicker(selection: $selection)
                .navigationTitle("Select Apps to Block")
                .navigationBarItems(trailing: Button("Done") {
                    onDismiss(selection)
                    presentationMode.wrappedValue.dismiss()
                })
        }
    }
}
#endif
