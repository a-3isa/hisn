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
             
             // We can't easily filter tokens by bundleIds because tokens are opaque.
             // However, we MUST fail fast if we don't have a saved selection, as we cannot apply shields without it.
             guard let savedSelection = ScreenTimeService.shared.loadBlockedApps(),
                   !savedSelection.applicationTokens.isEmpty else {
                 os_log("applyShields: No saved tokens found.", log: logger, type: .error)
                 result(FlutterError(code: "NO_SELECTION", message: "No apps selected in Screen Time picker", details: nil))
                 return
             }
             
             // If input bundleIds is empty, assume clear shields
             if bundleIds.isEmpty {
                 AppGroupManager.writeBlockedBundleIds([])
                 let store = ManagedSettingsStore()
                 store.shield.applications = nil
                 store.shield.webDomains = nil
                 ScreenTimeService.shared.clearBlockedApps()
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
             
             // User Requirement: "return an error ... if mapping is not possible"
             // STRICT VALIDATION: Ensure ALL requested bundle IDs were found.
             if matchedTokens.count != bundleIds.count {
                 // Identify missing bundle IDs for debugging/logging
                 let mappedBundleIds = matchedTokens.compactMap { Application(token: $0).bundleIdentifier }
                 let missing = Set(bundleIds).subtracting(mappedBundleIds)
                 
                 os_log("applyShields: MAPPING FAILED. Requested %d, found %d. Missing: %{public}@", log: logger, type: .error, bundleIds.count, matchedTokens.count, missing.description)
                 
                 result(FlutterError(code: "MAPPING_FAILED", message: "One or more selected apps could not be shielded. Please re-select apps in the picker.", details: ["missing": Array(missing)]))
                 return
             }
             
             os_log("applyShields: Applying shields for %d apps (requested: %d)", log: logger, type: .info, matchedTokens.count, bundleIds.count)
             // T004/T011: Write blocked bundle IDs to App Group for DeviceActivityMonitor
             AppGroupManager.writeBlockedBundleIds(bundleIds)
             let store = ManagedSettingsStore()
             store.shield.applications = matchedTokens

             // Persist the NEW selection so restoreShieldsOnLaunch works correctly
             var newSelection = FamilyActivitySelection()
             newSelection.applicationTokens = matchedTokens
             ScreenTimeService.shared.saveBlockedApps(selection: newSelection)
             
             // Sync ayah data to App Group for Shield extensions
             channel.invokeMethod("getCurrentAyahData", arguments: nil) { resultData in
                 var text = "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ"
                 var ref = "Bismillah"
                 var surahId = 1
                 var ayahNum = 1
                 var cat = "General"
                 var contentType = "quran"
                 var adhkarId = 0

                 if let data = resultData as? [String: Any] {
                     if let t = data["ayah_text"] as? String, !t.isEmpty { text = t }
                     if let r = data["ayah_reference"] as? String { ref = r }
                     if let s = data["ayah_surah_id"] as? Int { surahId = s }
                     if let a = data["ayah_ayah_num"] as? Int { ayahNum = a }
                     if let c = data["ayah_category_name"] as? String { cat = c }
                     if let type = data["content_type"] as? String { contentType = type }
                     if let aid = data["ayah_adhkar_id"] as? Int { adhkarId = aid }
                 }
                 
                 AppGroupManager.writeAyahData(text: text, reference: ref, surahId: surahId, ayahNum: ayahNum, categoryName: cat, contentType: contentType, adhkarId: adhkarId)
             }

             result(nil)
        case "removeShields":
            let store = ManagedSettingsStore()
            if #available(iOS 16.0, *) {
                store.clearAllSettings()
            } else {
                store.shield.applications = nil
                store.shield.webDomains = nil
            }
            result(nil)
        case "syncAyahDataToAppGroup":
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
        
        // Extract Bundle IDs to return to Flutter
        var extractedIds: [String] = []
        for token in newSelection.applicationTokens {
            if let bundleId = Application(token: token).bundleIdentifier {
                extractedIds.append(bundleId)
            }
        }
        
        // User Requirement: "if not feasible [to extract], return a failure/error ... rather than an empty list"
        if !newSelection.applicationTokens.isEmpty && extractedIds.isEmpty {
             self.pickerCallback?(FlutterError(code: "PRIVACY_RESTRICTION", message: "Cannot extract bundle IDs from selection due to Apple privacy restrictions.", details: nil))
        } else {
             self.pickerCallback?(extractedIds)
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
