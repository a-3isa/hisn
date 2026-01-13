// lib/services/timing_service.dart
// Service for time-based content categorization and smart timing

import '../utils/constants.dart';

/// TimingService handles time-based content categorization.
///
/// Determines the appropriate category of content to show based on
/// the current time of day, enabling "smart timing" features.
class TimingService {
  /// Singleton instance
  static final TimingService _instance = TimingService._internal();
  factory TimingService() => _instance;
  TimingService._internal();

  /// Get the current time category based on hour of day.
  ///
  /// Time categories:
  /// - 05:00-12:00: morning_motivation
  /// - 12:00-15:00: midday_focus
  /// - 15:00-18:00: afternoon_perseverance
  /// - 18:00-21:00: evening_gratitude
  /// - 21:00-05:00: night_peace
  String getCurrentTimeCategory() {
    final hour = DateTime.now().hour;

    if (hour >= 5 && hour < 12) {
      return AppConstants.categoryMorningMotivation;
    } else if (hour >= 12 && hour < 15) {
      return AppConstants.categoryMiddayFocus;
    } else if (hour >= 15 && hour < 18) {
      return 'afternoon_perseverance';
    } else if (hour >= 18 && hour < 21) {
      return 'evening_gratitude';
    } else {
      return AppConstants.categoryNightPeace;
    }
  }

  /// Get a user-friendly time label with emoji.
  ///
  /// Returns a formatted string like "🌅 Morning Reminder"
  String getTimeLabel() {
    final hour = DateTime.now().hour;

    if (hour >= 5 && hour < 12) {
      return '🌅 Morning Reminder';
    } else if (hour >= 12 && hour < 15) {
      return '☀️ Midday Focus';
    } else if (hour >= 15 && hour < 18) {
      return '⚡ Afternoon Strength';
    } else if (hour >= 18 && hour < 21) {
      return '🌆 Evening Reflection';
    } else {
      return '🌙 Night Peace';
    }
  }

  /// Get greeting based on time of day
  String getGreeting() {
    final hour = DateTime.now().hour;

    if (hour >= 5 && hour < 12) {
      return 'صباح الخير'; // Good morning
    } else if (hour >= 12 && hour < 17) {
      return 'مساء النور'; // Good afternoon
    } else {
      return 'مساء الخير'; // Good evening
    }
  }

  /// Get English greeting based on time of day
  String getGreetingEn() {
    final hour = DateTime.now().hour;

    if (hour >= 5 && hour < 12) {
      return 'Good Morning';
    } else if (hour >= 12 && hour < 17) {
      return 'Good Afternoon';
    } else {
      return 'Good Evening';
    }
  }

  /// Check if it's prayer time (approximate)
  ///
  /// Returns the name of the upcoming or current prayer, if applicable.
  /// This is a simplified version - real prayer times would need location.
  String? getCurrentPrayerTime() {
    final hour = DateTime.now().hour;

    // Very rough approximations - would need proper calculation
    if (hour >= 4 && hour < 6) {
      return 'Fajr';
    } else if (hour >= 12 && hour < 14) {
      return 'Dhuhr';
    } else if (hour >= 15 && hour < 17) {
      return 'Asr';
    } else if (hour >= 18 && hour < 19) {
      return 'Maghrib';
    } else if (hour >= 19 && hour < 21) {
      return 'Isha';
    }
    return null;
  }

  /// Check if current time is considered "active hours"
  ///
  /// Active hours are when users are typically using their phones.
  bool isActiveHours() {
    final hour = DateTime.now().hour;
    // Consider 7am - 11pm as active hours
    return hour >= 7 && hour < 23;
  }

  /// Get the recommended content tone for current time
  String getRecommendedTone() {
    final category = getCurrentTimeCategory();

    switch (category) {
      case AppConstants.categoryMorningMotivation:
        return 'motivational';
      case AppConstants.categoryMiddayFocus:
        return 'focused';
      case 'afternoon_perseverance':
        return 'encouraging';
      case 'evening_gratitude':
        return 'grateful';
      case AppConstants.categoryNightPeace:
        return 'peaceful';
      default:
        return 'reflective';
    }
  }

  /// Get time until next category change (in minutes)
  int getMinutesUntilNextCategory() {
    final now = DateTime.now();
    final hour = now.hour;

    int nextCategoryHour;
    if (hour >= 5 && hour < 12) {
      nextCategoryHour = 12;
    } else if (hour >= 12 && hour < 15) {
      nextCategoryHour = 15;
    } else if (hour >= 15 && hour < 18) {
      nextCategoryHour = 18;
    } else if (hour >= 18 && hour < 21) {
      nextCategoryHour = 21;
    } else {
      // Night extends to 5am
      nextCategoryHour = hour < 5 ? 5 : 5 + 24;
    }

    final nextTime = DateTime(now.year, now.month, now.day, nextCategoryHour);
    var diff = nextTime.difference(now).inMinutes;
    if (diff < 0) {
      diff += 24 * 60; // Add a day if negative
    }
    return diff;
  }
}
