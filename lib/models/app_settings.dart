// lib/models/app_settings.dart
// AppSettings model for user preferences and app configuration

import 'dart:convert';

/// AppSettings stores all user preferences and app configuration options.
///
/// This model handles serialization for SharedPreferences storage.
class AppSettings {
  /// Duration in seconds to display content during interruptions (default: 5)
  final int displayDuration;

  /// Maximum daily interruptions (0 = unlimited)
  final int dailyInterruptionLimit;

  /// List of enabled content types (e.g., ['quran', 'hadith', 'wisdom'])
  final List<String> contentPreferences;

  /// Language preference: 'ar_en' (both), 'ar' (Arabic only), 'en' (English only)
  final String language;

  /// Theme preference: 'dark', 'light', 'auto'
  final String theme;

  /// Enable smart timing based on usage patterns
  final bool smartTiming;

  /// Whether ads are enabled (for non-donors)
  final bool adsEnabled;

  /// Whether user has donated to support the app
  final bool hasDonated;

  /// Whether onboarding has been completed
  final bool onboardingCompleted;

  /// Whether prayer tracking is enabled
  final bool prayerTrackingEnabled;

  /// Last time settings were updated
  final DateTime? lastUpdated;

  /// Creates AppSettings with the given values or defaults
  const AppSettings({
    this.displayDuration = 5,
    this.dailyInterruptionLimit = 0,
    this.contentPreferences = const ['quran'],
    this.language = 'ar_en',
    this.theme = 'dark',
    this.smartTiming = true,
    this.adsEnabled = false,
    this.hasDonated = false,
    this.onboardingCompleted = false,
    this.prayerTrackingEnabled = false,
    this.lastUpdated,
  });

  /// Creates default settings
  factory AppSettings.defaults() {
    return AppSettings(
      displayDuration: 5,
      dailyInterruptionLimit: 0,
      contentPreferences: const ['quran'],
      language: 'ar_en',
      theme: 'dark',
      smartTiming: true,
      adsEnabled: false,
      hasDonated: false,
      onboardingCompleted: false,
      prayerTrackingEnabled: false,
      lastUpdated: DateTime.now(),
    );
  }

  /// Creates AppSettings from JSON map
  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      displayDuration: json['displayDuration'] as int? ?? 5,
      dailyInterruptionLimit: json['dailyInterruptionLimit'] as int? ?? 0,
      contentPreferences:
          (json['contentPreferences'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const ['quran'],
      language: json['language'] as String? ?? 'ar_en',
      theme: json['theme'] as String? ?? 'dark',
      smartTiming: json['smartTiming'] as bool? ?? true,
      adsEnabled: json['adsEnabled'] as bool? ?? false,
      hasDonated: json['hasDonated'] as bool? ?? false,
      onboardingCompleted: json['onboardingCompleted'] as bool? ?? false,
      prayerTrackingEnabled: json['prayerTrackingEnabled'] as bool? ?? false,
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.tryParse(json['lastUpdated'] as String)
          : null,
    );
  }

  /// Creates AppSettings from JSON string
  factory AppSettings.fromJsonString(String jsonString) {
    return AppSettings.fromJson(
      json.decode(jsonString) as Map<String, dynamic>,
    );
  }

  /// Converts AppSettings to JSON map
  Map<String, dynamic> toJson() {
    return {
      'displayDuration': displayDuration,
      'dailyInterruptionLimit': dailyInterruptionLimit,
      'contentPreferences': contentPreferences,
      'language': language,
      'theme': theme,
      'smartTiming': smartTiming,
      'adsEnabled': adsEnabled,
      'hasDonated': hasDonated,
      'onboardingCompleted': onboardingCompleted,
      'prayerTrackingEnabled': prayerTrackingEnabled,
      'lastUpdated': lastUpdated?.toIso8601String(),
    };
  }

  /// Converts AppSettings to JSON string
  String toJsonString() => json.encode(toJson());

  /// Creates a copy of this AppSettings with the given fields replaced
  AppSettings copyWith({
    int? displayDuration,
    int? dailyInterruptionLimit,
    List<String>? contentPreferences,
    String? language,
    String? theme,
    bool? smartTiming,
    bool? adsEnabled,
    bool? hasDonated,
    bool? onboardingCompleted,
    bool? prayerTrackingEnabled,
    DateTime? lastUpdated,
  }) {
    return AppSettings(
      displayDuration: displayDuration ?? this.displayDuration,
      dailyInterruptionLimit:
          dailyInterruptionLimit ?? this.dailyInterruptionLimit,
      contentPreferences: contentPreferences ?? this.contentPreferences,
      language: language ?? this.language,
      theme: theme ?? this.theme,
      smartTiming: smartTiming ?? this.smartTiming,
      adsEnabled: adsEnabled ?? this.adsEnabled,
      hasDonated: hasDonated ?? this.hasDonated,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      prayerTrackingEnabled:
          prayerTrackingEnabled ?? this.prayerTrackingEnabled,
      lastUpdated: lastUpdated ?? DateTime.now(),
    );
  }

  /// Whether Quran content is enabled
  bool get isQuranEnabled => contentPreferences.contains('quran');

  /// Whether to show Arabic text
  bool get showArabic => language == 'ar_en' || language == 'ar';

  /// Whether to show English text
  bool get showEnglish => language == 'ar_en' || language == 'en';

  /// Whether unlimited interruptions are enabled
  bool get isUnlimitedInterruptions => dailyInterruptionLimit == 0;

  /// Language display name
  String get languageDisplayName {
    switch (language) {
      case 'ar_en':
        return 'Arabic + English';
      case 'ar':
        return 'Arabic only';
      case 'en':
        return 'English only';
      default:
        return 'Arabic + English';
    }
  }

  /// Theme display name
  String get themeDisplayName {
    switch (theme) {
      case 'dark':
        return 'Dark';
      case 'light':
        return 'Light';
      case 'auto':
        return 'Auto';
      default:
        return 'Dark';
    }
  }

  @override
  String toString() {
    return 'AppSettings(displayDuration: $displayDuration, language: $language, theme: $theme)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppSettings &&
        other.displayDuration == displayDuration &&
        other.dailyInterruptionLimit == dailyInterruptionLimit &&
        other.language == language &&
        other.theme == theme &&
        other.smartTiming == smartTiming &&
        other.adsEnabled == adsEnabled &&
        other.hasDonated == hasDonated;
  }

  @override
  int get hashCode {
    return Object.hash(
      displayDuration,
      dailyInterruptionLimit,
      language,
      theme,
      smartTiming,
      adsEnabled,
      hasDonated,
    );
  }
}
