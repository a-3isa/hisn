// lib/services/analytics_service.dart
// Local analytics service using StorageService (no Firebase)

import 'package:flutter/foundation.dart';

import 'storage_service.dart';

/// AnalyticsService provides local tracking for user events.
///
/// Uses StorageService to persist:
/// - User choices (continue or exit)
/// - Reading progress (ayahs and thikr counts)
class AnalyticsService {
  /// Singleton instance
  static final AnalyticsService _instance = AnalyticsService._internal();
  factory AnalyticsService() => _instance;
  AnalyticsService._internal();

  /// Log when onboarding is completed (stored as a flag)
  void logOnboardingComplete() {
    _log('Onboarding complete');
    // Already handled by StorageService.setOnboardingComplete()
  }

  /// Log when apps are saved after selection
  void logAppsSaved(int appCount) {
    _log('Apps saved: $appCount apps');
    // Blocked apps are saved via StorageService.saveBlockedApps()
  }

  /// Log user action on intervention overlay (close app vs continue)
  /// This is already tracked in UserStatistics via recordInterruption()
  void logUserAction({
    required String action, // 'close_app' or 'continue'
    required String contentId,
  }) {
    _log('User action: $action on $contentId');
    // Stats are handled by intervention_overlay_screen calling:
    // stats.recordInterruption(closedApp: ..., contentId: ...)
  }

  /// Get reading progress summary
  Map<String, int> getReadingProgress() {
    final stats = StorageService.loadStatistics();

    int ayahsRead = 0;
    int thikrRead = 0;
    int supplications = 0;
    int wisdom = 0;

    for (final entry in stats.contentViewed.entries) {
      final id = entry.key;
      final count = entry.value;

      if (id.startsWith('quran_')) {
        ayahsRead += count;
      } else if (id.startsWith('supplication_')) {
        supplications += count;
        thikrRead += count; // Supplications count as thikr
      } else if (id.startsWith('hadith_')) {
        thikrRead += count;
      } else if (id.startsWith('wisdom_')) {
        wisdom += count;
      }
    }

    return {
      'ayahs_read': ayahsRead,
      'thikr_read': thikrRead,
      'supplications': supplications,
      'wisdom': wisdom,
      'total_content': stats.contentViewed.length,
      'times_closed_app': stats.timesClosedApp,
      'times_continued': stats.timesContinued,
    };
  }

  /// Get quick stat: how many times user chose to close app
  int get timesClosedApp => StorageService.loadStatistics().timesClosedApp;

  /// Get quick stat: how many times user chose to continue
  int get timesContinued => StorageService.loadStatistics().timesContinued;

  /// Get quick stat: total ayahs read
  int get ayahsRead => getReadingProgress()['ayahs_read'] ?? 0;

  /// Get quick stat: total thikr read
  int get thikrRead => getReadingProgress()['thikr_read'] ?? 0;

  void _log(String message) {
    if (kDebugMode) print('[AnalyticsService] $message');
  }
}
