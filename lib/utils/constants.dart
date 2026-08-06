// lib/utils/constants.dart
// Application-wide constants for Hesn app

import 'package:flutter/material.dart';

/// AppConstants contains all constant values used throughout the app.
///
/// This includes colors, storage keys, content categories, and
/// motivational messages.
class AppConstants {
  // Prevent instantiation
  AppConstants._();

  // ========== App Info ==========

  static const String appName = 'Hisn';
  static const String appNameArabic = 'حصن';
  static const String appTagline = 'Your Spiritual Fortress';
  static const String appTaglineArabic = 'حصنك الروحي';

  /// When false, build is for "notification content only" (no Family Controls on iOS).
  /// App selection screen is hidden; use content notifications only.
  /// Set via: flutter build ios --dart-define=HESN_USE_FAMILY_CONTROLS=false
  static bool get useFamilyControls =>
      bool.fromEnvironment('HESN_USE_FAMILY_CONTROLS', defaultValue: true); // ignore: prefer_const_constructors

  // ========== Colors ==========

  /// Primary brand color - Islamic green
  // ignore: unnecessary_const - prefer_const_constructors wants const Color
  static const Color primaryGreen = const Color(0xFF0D7C66);

  /// Secondary accent color - Gold
  static const Color secondaryGold = Color(0xFFD4AF37);

  /// Dark background color
  static const Color backgroundDark = Color(0xFF0A1128);

  /// Mid-tone background/accent
  static const Color backgroundMid = Color(0xFF41B3A3);

  /// Primary text color (for dark theme)
  static const Color textPrimary = Color(0xFFFFFFFF);

  /// Secondary text color
  static const Color textSecondary = Color(0xFFB8C5D6);

  /// Success state color
  static const Color success = Color(0xFF10B981);

  /// Warning state color
  static const Color warning = Color(0xFFF59E0B);

  /// Error state color
  static const Color error = Color(0xFFEF4444);

  /// Transparent overlay colors (for dark theme)
  static const Color overlayLight = Color(0x1AFFFFFF); // 10% white
  static const Color overlayMedium = Color(0x33FFFFFF); // 20% white

  // ========== Light Theme Colors ==========

  /// Light background color
  static const Color backgroundLight = Color(0xFFF8FAFC);

  /// Light mid-tone background
  static const Color backgroundLightMid = Color(0xFFFFFFFF);

  /// Primary text color (for light theme)
  static const Color textPrimaryLight = Color(0xFF1E293B);

  /// Secondary text color (for light theme)
  static const Color textSecondaryLight = Color(0xFF64748B);

  /// Transparent overlay colors (for light theme)
  static const Color overlayDark = Color(0x0D000000); // 5% black
  static const Color overlayDarkMedium = Color(0x1A000000); // 10% black

  /// Border color
  static const Color borderColor = Color(0x1A0D7C66); // 10% primary
  static const Color divider = Color(0xFF2C3E50);

  /// Gradient colors
  static const List<Color> primaryGradient = [primaryGreen, backgroundMid];
  static const List<Color> goldGradient = [secondaryGold, Color(0xFFB8860B)];

  // ========== Storage Keys ==========

  /// SharedPreferences keys
  /// Note: Keys prefixed with "flutter." are accessible to native code
  static const String keyAppSettings = 'hesn_app_settings';
  static const String keyUserStats = 'hesn_user_statistics';
  static const String keyBlockedApps = 'hesn_blocked_apps';
  static const String keyOnboardingComplete = 'hesn_onboarding_complete';
  static const String keyLastInterruptionDate = 'hesn_last_interruption';
  static const String keyDailyInterruptionCount = 'hesn_daily_count';
  static const String keyContentCache = 'hesn_content_cache';
  static const String keyLastContentUpdate = 'hesn_last_content_update';

  /// Content scheduling keys (used by both Flutter and Native)
  static const String keyScheduledContent =
      'scheduled_content'; // Flutter writes, Native reads
  static const String keyQuranContentIndex = 'quran_content_index';
  static const String keyHisnContentIndex = 'hisn_content_index';

  /// Prayer completion key builder
  static String getPrayerCompletedKey(String date, String prayerName) {
    return 'prayer_completed_${date}_${prayerName.toLowerCase()}';
  }

  /// Hive box names
  static const String hiveContentBox = 'content_box';
  static const String hiveSettingsBox = 'settings_box';
  // ignore: unused_field - kept for potential future use
  static const String hiveStatsBox =
      'stats_box'; // Deprecated: stats now in SharedPreferences

  // ========== Time Categories ==========

  /// Time-based content categories for smart selection
  static const String categoryMorningMotivation = 'morning_motivation';
  static const String categoryMiddayFocus = 'midday_focus';
  static const String categoryEveningReflection = 'evening_reflection';
  static const String categoryNightPeace = 'night_peace';
  static const String categoryGeneral = 'general';

  /// Get time category based on current hour
  static String getCurrentTimeCategory() {
    final hour = DateTime.now().hour;

    if (hour >= 5 && hour < 12) {
      return categoryMorningMotivation;
    } else if (hour >= 12 && hour < 17) {
      return categoryMiddayFocus;
    } else if (hour >= 17 && hour < 21) {
      return categoryEveningReflection;
    } else {
      return categoryNightPeace;
    }
  }

  /// Time category display names
  static const Map<String, String> timeCategoryNames = {
    categoryMorningMotivation: 'Morning Motivation',
    categoryMiddayFocus: 'Midday Focus',
    categoryEveningReflection: 'Evening Reflection',
    categoryNightPeace: 'Night Peace',
    categoryGeneral: 'General',
  };

  // ========== Content Types ==========

  static const String contentTypeQuran = 'quran';

  static const List<String> allContentTypes = [contentTypeQuran];

  /// Content type display names
  static const Map<String, String> contentTypeNames = {
    contentTypeQuran: 'Quran',
  };

  /// Content type icons
  static const Map<String, IconData> contentTypeIcons = {
    contentTypeQuran: Icons.menu_book_rounded,
  };

  // ========== Praise Messages ==========
  /// Encouraging messages shown when user closes an app
  static const List<Map<String, String>> praiseMessages = [
    {
      'ar': 'ما شاء الله! خيار ممتاز، روحك تشكرك.',
      'en': 'MashaAllah! Excellent choice. Your soul thanks you.',
    },
    {
      'ar': 'بارك الله فيك! خطوة أخرى نحو اليقظة.',
      'en': 'Barakallahu feek! Another step towards mindfulness.',
    },
    {
      'ar': 'سبحان الله! اخترت الأفضل. استمر!',
      'en': 'SubhanAllah! You chose what\'s better. Keep going!',
    },
    {
      'ar': 'الله أكبر! إرادتك تزداد قوة.',
      'en': 'Allahu Akbar! Your willpower is growing stronger.',
    },
    {
      'ar': 'ما شاء الله! أنت تبني عادات جميلة.',
      'en': 'MashaAllah! You\'re building beautiful habits.',
    },
    {
      'ar': 'الحمد لله! كل خيار يحتسب. أحسنت!',
      'en': 'Alhamdulillah! Every choice counts. Well done!',
    },
    {
      'ar': 'جزاك الله خيراً! أنت تستثمر في آخرتك.',
      'en': 'JazakAllah khair! You\'re investing in your akhirah.',
    },
    {
      'ar': 'تبارك الله! حصنك يزداد قوة كل يوم.',
      'en': 'TabarakAllah! Your fortress grows stronger each day.',
    },
  ];

  /// Get a random praise message
  static Map<String, String> getRandomPraiseMessage() {
    final random =
        DateTime.now().millisecondsSinceEpoch % praiseMessages.length;
    return praiseMessages[random];
  }

  // ========== Animation Durations ==========

  static const Duration animationFast = Duration(milliseconds: 150);
  static const Duration animationNormal = Duration(milliseconds: 300);
  static const Duration animationSlow = Duration(milliseconds: 500);
  static const Duration splashDuration = Duration(milliseconds: 2500);

  // ========== Default Values ==========

  static const int defaultDisplayDuration = 5; // seconds
  static const int minDisplayDuration = 3;
  static const int maxDisplayDuration = 15;
  static const int defaultDailyLimit = 0; // 0 = unlimited

  // ========== Interruption Intervals ==========
  static const int defaultInterruptionInterval = 30; // 30 minutes
  static const List<int> interruptionIntervals = [0, 10, 20, 30, 60];

  /// Seconds the reminder overlay stays up before closing itself. 0 = wait for
  /// the user. Values are deliberately distinct from the legacy 5/10 defaults
  /// so `AppSettings.fromJson` can tell a real choice from a stale default.
  static const List<int> overlayDisplayDurations = [0, 15, 30, 60];

  /// Content notification: show verse/dhikr when user hasn't opened blocked app for X minutes. 0 = off.
  static const List<int> contentNotificationIntervals = [0, 30, 60, 120];

  // ========== Popular Apps to Block ==========

  /// Common social media and distraction apps
  static const List<Map<String, String>> popularAppsToBlock = [
    {'name': 'Instagram', 'package': 'com.instagram.android'},
    {'name': 'TikTok', 'package': 'com.zhiliaoapp.musically'},
    {'name': 'Facebook', 'package': 'com.facebook.katana'},
    {'name': 'Twitter/X', 'package': 'com.twitter.android'},
    {'name': 'YouTube', 'package': 'com.google.android.youtube'},
    {'name': 'Snapchat', 'package': 'com.snapchat.android'},
    {'name': 'Reddit', 'package': 'com.reddit.frontpage'},
    {'name': 'Discord', 'package': 'com.discord'},
  ];

  // ========== Alternative Activities ==========

  /// Alternative useful activities to suggest instead of scrolling
  static const List<Map<String, dynamic>> alternativeActivities = [
    {
      'title': 'Read Quran',
      'titleAr': 'اقرأ القرآن',
      'icon': '📖',
      'duration': '5 min',
      'durationAr': '٥ دقائق',
      'type': 'quran',
    },
    {
      'title': 'Do Dhikr',
      'titleAr': 'اذكر الله',
      'icon': '📿',
      'duration': '2 min',
      'durationAr': 'دقيقتان',
      'type': 'dhikr',
    },
    {
      'title': 'Pray Two Rakats',
      'titleAr': 'صل ركعتين',
      'icon': '🕌',
      'duration': '5 min',
      'durationAr': '٥ دقائق',
      'type': 'prayer',
    },
    {
      'title': 'Deep Breathing',
      'titleAr': 'تفس عميق',
      'icon': '🧘',
      'duration': '1 min',
      'durationAr': 'دقيقة',
      'type': 'breathing',
    },
    {
      'title': 'Make Du\'a',
      'titleAr': 'ادع الله',
      'icon': '🤲',
      'duration': '3 min',
      'durationAr': '٣ دقائق',
      'type': 'dua',
    },
    {
      'title': 'Drink Water',
      'titleAr': 'اشرب ماء',
      'icon': '💧',
      'duration': '1 min',
      'durationAr': 'دقيقة',
      'type': 'health',
    },
  ];
}

/// AppSpacing contains standardized spacing values
class AppSpacing {
  AppSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double xxl = 48.0;

  static const EdgeInsets paddingXs = EdgeInsets.all(xs);
  static const EdgeInsets paddingSm = EdgeInsets.all(sm);
  static const EdgeInsets paddingMd = EdgeInsets.all(md);
  static const EdgeInsets paddingLg = EdgeInsets.all(lg);
  static const EdgeInsets paddingXl = EdgeInsets.all(xl);

  static const EdgeInsets screenPadding = EdgeInsets.symmetric(
    horizontal: md,
    vertical: lg,
  );
}

/// AppRadius contains standardized border radius values
class AppRadius {
  AppRadius._();

  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
  static const double full = 9999.0;

  static final BorderRadius borderRadiusSm = BorderRadius.circular(sm);
  static final BorderRadius borderRadiusMd = BorderRadius.circular(md);
  static final BorderRadius borderRadiusLg = BorderRadius.circular(lg);
  static final BorderRadius borderRadiusXl = BorderRadius.circular(xl);
}
