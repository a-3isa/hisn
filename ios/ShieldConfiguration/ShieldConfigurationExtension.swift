import ManagedSettings
import ManagedSettingsUI
import UIKit

// Local helper to ensure independent build
private struct AppGroupHelper {
    static let APP_GROUP_ID = "group.com.ahmed.hisn"
    
    static func getUserDefaults() -> UserDefaults? {
        return UserDefaults(suiteName: APP_GROUP_ID)
    }
    
    static func readAyahData() -> [String: Any]? {
        guard let defaults = getUserDefaults() else { return nil }
        
        var data: [String: Any] = [:]
        if let text = defaults.string(forKey: "ayah_text") { data["ayah_text"] = text }
        if let ref = defaults.string(forKey: "ayah_reference") { data["ayah_reference"] = ref }
        if let type = defaults.string(forKey: "content_type") { data["content_type"] = type }
        return data
    }
}

class ShieldConfigurationProvider: ShieldConfigurationDataSource {
    
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        let isArabic = Locale.current.languageCode == "ar"
        // Read ayah data from App Group
        let ayahData = AppGroupHelper.readAyahData()
        let ayahText = ayahData?["ayah_text"] as? String ?? "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ"
        let ayahRef = ayahData?["ayah_reference"] as? String ?? ""
        let contentType = ayahData?["content_type"] as? String ?? "quran"
        
        // Define content-aware properties
        let iconName: String
        
        if contentType == "quran" {
            iconName = "book.fill" // Or "book.quran" if available, but "book.fill" is safe
        } else {
            // Adhkar / Hisn / Supplication
            iconName = "moon.stars.fill" // Appropriate for spiritual reflection
        }
        
        let titleText = isArabic ? "خذ لحظة تذكّر" : "Take a moment"
        
        // Format subtitle: Text + visual separation + Ref
        let subtitleText: String
        if ayahRef.isEmpty {
            subtitleText = ayahText
        } else {
             // Add an em-dash for clean separation
            subtitleText = "\(ayahText)\n\n— \(ayahRef)"
        }
        
        let icon = UIImage(systemName: iconName) ?? UIImage()
        return ShieldConfiguration(
            backgroundBlurStyle: .systemMaterial,
            backgroundColor: UIColor.systemBackground.withAlphaComponent(0.8),
            icon: icon,
            title: ShieldConfiguration.Label(text: titleText, color: .label),
            subtitle: ShieldConfiguration.Label(text: subtitleText, color: .label),
            primaryButtonLabel: ShieldConfiguration.Label(
                text: isArabic ? "قرأت، متابعة" : "I have read, proceed",
                color: .systemBlue
            )
        )
    }
    
    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        return configuration(shielding: application)
    }
    
    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        return configuration(shielding: .init(bundleIdentifier: "com.apple.safari"))
    }
    
    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        return configuration(shielding: webDomain)
    }
}
