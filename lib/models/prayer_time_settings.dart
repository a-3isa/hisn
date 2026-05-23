// lib/models/prayer_time_settings.dart
// Prayer time settings model for storing user's location and calculation preferences

import 'dart:convert';

/// PrayerTimeSettings stores user's location and prayer calculation preferences.
///
/// This model handles serialization for storage.
class PrayerTimeSettings {
  /// User's latitude coordinate
  final double latitude;

  /// User's longitude coordinate
  final double longitude;

  /// Calculation method: 'egyptian', 'north_america', 'muslim_world_league', 'karachi', 'dubai', 'kuwait',
  /// 'umm_al_qura', 'qatar', 'singapore', 'moon_sighting_committee', 'turkey', 'tehran'
  final String calculationMethod;

  /// Madhab for Asr calculation: 'shafi' or 'hanafi'
  final String madhab;

  /// Whether prayer tracking is enabled
  final bool enabled;

  /// Last time settings were updated
  final DateTime? lastUpdated;

  /// Source of the saved coordinates: 'device' (GPS) or 'ipEstimate' (IP-based).
  /// Defaults to 'device' for backward-compatible persisted JSON.
  final String locationSource;

  /// High latitude rule for Fajr/Isha twilight calculation.
  /// Values: 'middle_of_the_night', 'seventh_of_the_night', 'twilight_angle'.
  /// Critical for users above ~48°N (Europe, Canada, Russia, etc.).
  final String highLatitudeRule;

  const PrayerTimeSettings({
    required this.latitude,
    required this.longitude,
    this.calculationMethod = 'egyptian',
    this.madhab = 'shafi',
    this.enabled = true,
    this.lastUpdated,
    this.locationSource = 'device',
    this.highLatitudeRule = 'middle_of_the_night',
  });

  /// Creates default settings (Cairo, Egypt location as example)
  factory PrayerTimeSettings.defaults() {
    return PrayerTimeSettings(
      latitude: 30.0444,
      longitude: 31.2357,
      calculationMethod: 'egyptian',
      madhab: 'shafi',
      enabled: false, // Disabled by default until user sets location
      lastUpdated: DateTime.now(),
    );
  }

  /// Creates PrayerTimeSettings from JSON map
  factory PrayerTimeSettings.fromJson(Map<String, dynamic> json) {
    return PrayerTimeSettings(
      latitude: json['latitude'] as double? ?? 30.0444,
      longitude: json['longitude'] as double? ?? 31.2357,
      calculationMethod: json['calculationMethod'] as String? ?? 'egyptian',
      madhab: json['madhab'] as String? ?? 'shafi',
      enabled: json['enabled'] as bool? ?? false,
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.tryParse(json['lastUpdated'] as String)
          : null,
      locationSource: json['locationSource'] as String? ?? 'device',
      highLatitudeRule: json['highLatitudeRule'] as String? ?? 'middle_of_the_night',
    );
  }

  /// Creates PrayerTimeSettings from JSON string
  factory PrayerTimeSettings.fromJsonString(String jsonString) {
    return PrayerTimeSettings.fromJson(
      json.decode(jsonString) as Map<String, dynamic>,
    );
  }

  /// Converts PrayerTimeSettings to JSON map
  Map<String, dynamic> toJson() {
    return {
      'latitude': latitude,
      'longitude': longitude,
      'calculationMethod': calculationMethod,
      'madhab': madhab,
      'enabled': enabled,
      'lastUpdated': lastUpdated?.toIso8601String(),
      'locationSource': locationSource,
      'highLatitudeRule': highLatitudeRule,
    };
  }

  /// Converts PrayerTimeSettings to JSON string
  String toJsonString() => json.encode(toJson());

  /// Creates a copy of this PrayerTimeSettings with the given fields replaced
  PrayerTimeSettings copyWith({
    double? latitude,
    double? longitude,
    String? calculationMethod,
    String? madhab,
    bool? enabled,
    DateTime? lastUpdated,
    String? locationSource,
    String? highLatitudeRule,
  }) {
    return PrayerTimeSettings(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      calculationMethod: calculationMethod ?? this.calculationMethod,
      madhab: madhab ?? this.madhab,
      enabled: enabled ?? this.enabled,
      lastUpdated: lastUpdated ?? DateTime.now(),
      locationSource: locationSource ?? this.locationSource,
      highLatitudeRule: highLatitudeRule ?? this.highLatitudeRule,
    );
  }

  /// Calculation method display name
  String get calculationMethodDisplayName {
    switch (calculationMethod) {
      case 'egyptian':
        return 'Egyptian General Authority of Survey';
      case 'north_america':
        return 'Islamic Society of North America (ISNA)';
      case 'muslim_world_league':
        return 'Muslim World League';
      case 'karachi':
        return 'University of Islamic Sciences, Karachi';
      case 'dubai':
        return 'Dubai';
      case 'kuwait':
        return 'Kuwait';
      case 'umm_al_qura':
        return 'Umm al-Qura, Makkah';
      case 'qatar':
        return 'Qatar';
      case 'singapore':
        return 'Majlis Ugama Islam Singapura';
      case 'moon_sighting_committee':
        return 'Moonsighting Committee (Khalid Shawkat)';
      case 'turkey':
        return 'Diyanet İşleri Başkanlığı, Turkey';
      case 'tehran':
        return 'Institute of Geophysics, Tehran';
      default:
        return 'Egyptian General Authority of Survey';
    }
  }

  /// Madhab display name
  String get madhabDisplayName {
    switch (madhab) {
      case 'shafi':
        return 'Shafi\'i / Maliki / Hanbali';
      case 'hanafi':
        return 'Hanafi';
      default:
        return 'Shafi\'i / Maliki / Hanbali';
    }
  }

  /// High latitude rule display name
  String get highLatitudeRuleDisplayName {
    switch (highLatitudeRule) {
      case 'middle_of_the_night':
        return 'Middle of the Night';
      case 'seventh_of_the_night':
        return 'Seventh of the Night';
      case 'twilight_angle':
        return 'Twilight Angle';
      default:
        return 'Middle of the Night';
    }
  }

  @override
  String toString() {
    return 'PrayerTimeSettings(lat: $latitude, lng: $longitude, method: $calculationMethod, madhab: $madhab, enabled: $enabled)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PrayerTimeSettings &&
        other.latitude == latitude &&
        other.longitude == longitude &&
        other.calculationMethod == calculationMethod &&
        other.madhab == madhab &&
        other.enabled == enabled &&
        other.locationSource == locationSource &&
        other.highLatitudeRule == highLatitudeRule;
  }

  @override
  int get hashCode {
    return Object.hash(latitude, longitude, calculationMethod, madhab, enabled, locationSource, highLatitudeRule);
  }
}
