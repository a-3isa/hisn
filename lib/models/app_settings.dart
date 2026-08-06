// lib/models/app_settings.dart
// AppSettings model for user preferences and app configuration

import 'dart:convert';

import '../utils/constants.dart';

/// AppSettings stores all user preferences and app configuration options.
///
/// This model handles serialization for SharedPreferences storage.
class AppSettings {
  /// Seconds the reminder overlay stays up before closing itself.
  /// 0 (default) means it waits for the user to dismiss it.
  final int displayDuration;

  /// Interruption interval in minutes (0 = always interrupt)
  final int interruptionIntervalMinutes;

  /// Content notification interval in minutes (0 = off). Show verse/dhikr notification when user hasn't opened a blocked app for this long. Separate from overlay interval.
  final int contentNotificationIntervalMinutes;

  /// List of enabled content types (default: Quran only)
  final List<String> contentPreferences;

  /// Language preference for CONTENT: 'ar_en' (both), 'ar' (Arabic only), 'en' (English only)
  final String language;

  /// UI Language preference: 'ar' (Arabic), 'en' (English), or null (System)
  /// Default is 'ar' as per user request.
  final String? appLanguage;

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

  /// If true, adhan notification plays no sound (notification still shown)
  final bool adhanMuted;

  /// If true, device vibrates when adhan notification is shown
  final bool adhanVibrate;

  /// Master switch for the reminder overlay. When false the overlay never shows
  /// for any blocked app and the Android monitoring service stands down, while
  /// prayer times and notifications keep working.
  final bool overlayEnabled;

  /// If true, show the overlay again during blocked app usage at the same interruption interval (not only when opening the app)
  final bool showOverlayDuringUsage;

  /// Last time settings were updated
  final DateTime? lastUpdated;

  /// Creates AppSettings with the given values or defaults
  const AppSettings({
    this.displayDuration = 0,
    this.interruptionIntervalMinutes = AppConstants.defaultInterruptionInterval,
    this.contentNotificationIntervalMinutes = 30,
    this.contentPreferences = const ['quran'],
    this.language = 'ar_en',
    this.appLanguage = 'ar', // Default to Arabic for UI
    this.theme = 'dark',
    this.smartTiming = true,
    this.adsEnabled = false,
    this.hasDonated = false,
    this.onboardingCompleted = false,
    this.prayerTrackingEnabled = false,
    this.adhanMuted = false,
    this.adhanVibrate = false,
    this.overlayEnabled = true,
    this.showOverlayDuringUsage = true,
    this.lastUpdated,
  });

  /// Creates default settings
  factory AppSettings.defaults() {
    return AppSettings(
      displayDuration: 0,
      interruptionIntervalMinutes: AppConstants.defaultInterruptionInterval,
      contentNotificationIntervalMinutes: 30,
      contentPreferences: const ['quran'],
      language: 'ar_en',
      appLanguage: 'ar',
      theme: 'dark',
      smartTiming: true,
      adsEnabled: false,
      hasDonated: false,
      onboardingCompleted: false,
      prayerTrackingEnabled: false,
      adhanMuted: false,
      adhanVibrate: false,
      overlayEnabled: true,
      showOverlayDuringUsage: true,
      lastUpdated: DateTime.now(),
    );
  }

  /// Reads the stored overlay display duration.
  ///
  /// `displayDuration` had no UI and no consumer before auto-dismiss existed, so
  /// every persisted value is a stale default (5 or 10) rather than a user
  /// choice. Those map to 0 (wait for the user) so existing installs do not
  /// suddenly start closing the overlay on their own. The values the settings
  /// screen writes (`AppConstants.overlayDisplayDurations`) avoid 5 and 10 for
  /// exactly this reason.
  static int _readDisplayDuration(int? stored) {
    if (stored == null || stored == 5 || stored == 10) return 0;
    return stored < 0 ? 0 : stored;
  }

  /// Creates AppSettings from JSON map
  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      displayDuration: _readDisplayDuration(json['displayDuration'] as int?),
      interruptionIntervalMinutes:
          json['interruptionIntervalMinutes'] as int? ??
          (json['dailyInterruptionLimit'] != null ? 15 : 10),
      contentNotificationIntervalMinutes:
          json['contentNotificationIntervalMinutes'] as int? ?? 30,
      contentPreferences:
          (json['contentPreferences'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const ['quran'],
      language: json['language'] as String? ?? 'ar_en',
      appLanguage: json['appLanguage'] as String? ?? 'ar',
      theme: json['theme'] as String? ?? 'dark',
      smartTiming: json['smartTiming'] as bool? ?? true,
      adsEnabled: json['adsEnabled'] as bool? ?? false,
      hasDonated: json['hasDonated'] as bool? ?? false,
      onboardingCompleted: json['onboardingCompleted'] as bool? ?? false,
      prayerTrackingEnabled: json['prayerTrackingEnabled'] as bool? ?? false,
      adhanMuted: json['adhanMuted'] as bool? ?? false,
      adhanVibrate: json['adhanVibrate'] as bool? ?? false,
      overlayEnabled: json['overlayEnabled'] as bool? ?? true,
      showOverlayDuringUsage: json['showOverlayDuringUsage'] as bool? ?? true,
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
      'interruptionIntervalMinutes': interruptionIntervalMinutes,
      'contentNotificationIntervalMinutes': contentNotificationIntervalMinutes,
      'contentPreferences': contentPreferences,
      'language': language,
      'appLanguage': appLanguage,
      'theme': theme,
      'smartTiming': smartTiming,
      'adsEnabled': adsEnabled,
      'hasDonated': hasDonated,
      'onboardingCompleted': onboardingCompleted,
      'prayerTrackingEnabled': prayerTrackingEnabled,
      'adhanMuted': adhanMuted,
      'adhanVibrate': adhanVibrate,
      'overlayEnabled': overlayEnabled,
      'showOverlayDuringUsage': showOverlayDuringUsage,
      'lastUpdated': lastUpdated?.toIso8601String(),
    };
  }

  /// Converts AppSettings to JSON string
  String toJsonString() => json.encode(toJson());

  /// Creates a copy of this AppSettings with the given fields replaced
  AppSettings copyWith({
    int? displayDuration,
    int? interruptionIntervalMinutes,
    int? contentNotificationIntervalMinutes,
    List<String>? contentPreferences,
    String? language,
    String? appLanguage,
    String? theme,
    bool? smartTiming,
    bool? adsEnabled,
    bool? hasDonated,
    bool? onboardingCompleted,
    bool? prayerTrackingEnabled,
    bool? adhanMuted,
    bool? adhanVibrate,
    bool? overlayEnabled,
    bool? showOverlayDuringUsage,
    DateTime? lastUpdated,
  }) {
    return AppSettings(
      displayDuration: displayDuration ?? this.displayDuration,
      interruptionIntervalMinutes:
          interruptionIntervalMinutes ?? this.interruptionIntervalMinutes,
      contentNotificationIntervalMinutes:
          contentNotificationIntervalMinutes ??
          this.contentNotificationIntervalMinutes,
      contentPreferences: contentPreferences ?? this.contentPreferences,
      language: language ?? this.language,
      appLanguage: appLanguage ?? this.appLanguage,
      theme: theme ?? this.theme,
      smartTiming: smartTiming ?? this.smartTiming,
      adsEnabled: adsEnabled ?? this.adsEnabled,
      hasDonated: hasDonated ?? this.hasDonated,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      prayerTrackingEnabled:
          prayerTrackingEnabled ?? this.prayerTrackingEnabled,
      adhanMuted: adhanMuted ?? this.adhanMuted,
      adhanVibrate: adhanVibrate ?? this.adhanVibrate,
      overlayEnabled: overlayEnabled ?? this.overlayEnabled,
      showOverlayDuringUsage:
          showOverlayDuringUsage ?? this.showOverlayDuringUsage,
      lastUpdated: lastUpdated ?? DateTime.now(),
    );
  }

  /// Whether Quran content is enabled
  bool get isQuranEnabled => contentPreferences.contains('quran');

  /// Whether Adhkar content is enabled
  bool get isAdhkarEnabled => contentPreferences.contains('adhkar');

  /// Whether to show Arabic text (Content)
  bool get showArabic => language == 'ar_en' || language == 'ar';

  /// Whether to show English text (Content)
  bool get showEnglish => language == 'ar_en' || language == 'en';

  /// Whether to interrupt on every open
  bool get isAlwaysInterrupt => interruptionIntervalMinutes == 0;

  /// Content Language display name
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

  /// UI Language display name
  String get appLanguageDisplayName {
    switch (appLanguage) {
      case 'ar':
        return 'Arabic';
      case 'en':
        return 'English';
      default:
        return 'System';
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
    return 'AppSettings(displayDuration: $displayDuration, language: $language, appLanguage: $appLanguage, theme: $theme)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppSettings &&
        other.displayDuration == displayDuration &&
        other.interruptionIntervalMinutes == interruptionIntervalMinutes &&
        other.contentNotificationIntervalMinutes ==
            contentNotificationIntervalMinutes &&
        other.contentPreferences.length ==
            contentPreferences.length && // Simple list check
        other.language == language &&
        other.appLanguage == appLanguage &&
        other.theme == theme &&
        other.smartTiming == smartTiming &&
        other.adsEnabled == adsEnabled &&
        other.hasDonated == hasDonated &&
        other.onboardingCompleted == onboardingCompleted &&
        other.prayerTrackingEnabled == prayerTrackingEnabled &&
        other.adhanMuted == adhanMuted &&
        other.adhanVibrate == adhanVibrate &&
        other.overlayEnabled == overlayEnabled &&
        other.showOverlayDuringUsage == showOverlayDuringUsage;
  }

  @override
  int get hashCode {
    return Object.hash(
      displayDuration,
      interruptionIntervalMinutes,
      language,
      appLanguage,
      theme,
      smartTiming,
      adsEnabled,
      hasDonated,
      onboardingCompleted,
      prayerTrackingEnabled,
      adhanMuted,
      adhanVibrate,
      overlayEnabled,
      showOverlayDuringUsage,
      // Leaving out lists/dates for simple hash or adding them if needed
    );
  }
}
