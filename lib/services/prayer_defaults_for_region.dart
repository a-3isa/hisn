// lib/services/prayer_defaults_for_region.dart
// Maps user's country + latitude to sensible prayer calculation defaults.

/// Recommended prayer calculation defaults for a given location.
class PrayerRegionDefaults {
  final String calculationMethod;
  final String madhab;
  final String highLatitudeRule;

  const PrayerRegionDefaults({
    required this.calculationMethod,
    required this.madhab,
    required this.highLatitudeRule,
  });
}

/// Returns recommended [PrayerRegionDefaults] from a country code and latitude.
///
/// Country codes follow ISO 3166-1 alpha-2 (uppercase). The latitude drives
/// the high-latitude rule independently of country, since countries like Russia
/// and Canada span huge latitude bands.
class PrayerDefaultsForRegion {
  static PrayerRegionDefaults forLocation({
    required double latitude,
    String? countryCode,
  }) {
    return PrayerRegionDefaults(
      calculationMethod: _method(countryCode),
      madhab: _madhab(countryCode),
      highLatitudeRule: _highLatRule(latitude),
    );
  }

  static String _method(String? code) {
    switch (code?.toUpperCase()) {
      // Arabian Peninsula — Umm al-Qura
      case 'SA': // Saudi Arabia
      case 'YE': // Yemen
      case 'OM': // Oman
        return 'umm_al_qura';

      // Qatar
      case 'QA':
        return 'qatar';

      // Kuwait & Bahrain
      case 'KW':
      case 'BH':
        return 'kuwait';

      // UAE
      case 'AE':
        return 'dubai';

      // North Africa — Egyptian method
      case 'EG': // Egypt
      case 'LY': // Libya
      case 'DZ': // Algeria
      case 'SD': // Sudan
      case 'SS': // South Sudan
      case 'SO': // Somalia
      case 'ER': // Eritrea
        return 'egyptian';

      // North America
      case 'US':
      case 'CA':
        return 'north_america';

      // South Asia — Karachi
      case 'PK': // Pakistan
      case 'IN': // India
      case 'BD': // Bangladesh
      case 'AF': // Afghanistan
      case 'MV': // Maldives
      case 'LK': // Sri Lanka
      case 'NP': // Nepal
        return 'karachi';

      // Southeast Asia — Singapore/MUIS
      case 'SG': // Singapore
      case 'MY': // Malaysia
      case 'ID': // Indonesia
      case 'PH': // Philippines
      case 'BN': // Brunei
      case 'TH': // Thailand
      case 'MM': // Myanmar
        return 'singapore';

      // Turkey
      case 'TR':
        return 'turkey';

      // Iran
      case 'IR':
        return 'tehran';

      // Everything else — Muslim World League (widely used globally)
      // Covers: North America (non-ISNA), Europe, Russia, Central Asia,
      // West/East Africa, Levant, Jordan, Morocco, Tunisia, Australia, etc.
      default:
        return 'muslim_world_league';
    }
  }

  static String _madhab(String? code) {
    // Hanafi countries (predominantly)
    const hanafi = {
      'TR', // Turkey
      'PK', // Pakistan
      'IN', // India (majority)
      'BD', // Bangladesh
      'AF', // Afghanistan
      'TM', // Turkmenistan
      'KZ', // Kazakhstan
      'KG', // Kyrgyzstan
      'TJ', // Tajikistan
      'UZ', // Uzbekistan
      'AZ', // Azerbaijan
      'BA', // Bosnia and Herzegovina
      'AL', // Albania
      'MK', // North Macedonia
      'ME', // Montenegro
      'XK', // Kosovo
      'RU', // Russia (Central Asian Muslim regions)
      'CN', // China (Uyghur population)
    };
    if (code != null && hanafi.contains(code.toUpperCase())) return 'hanafi';
    // Shafi'i is the majority madhab for Southeast Asia, East Africa,
    // Arabia, Egypt — and is the adhan library's Asr default.
    return 'shafi';
  }

  /// High-latitude rule is purely latitude-driven, independent of country.
  ///
  /// Above ~55°N (Scandinavia, northern Canada) twilight may never fully end
  /// in summer — seventh of the night is the standard accommodation.
  /// Between ~48-55°N (most of Europe, UK) middle of the night is standard.
  /// Below 48°N the rule has no practical effect; we still set a value for
  /// consistency.
  static String _highLatRule(double latitude) {
    if (latitude >= 55.0) return 'seventh_of_the_night';
    return 'middle_of_the_night';
  }
}
