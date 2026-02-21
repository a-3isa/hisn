// lib/models/user_statistics.dart
// UserStatistics model for tracking user engagement and progress

import 'dart:convert';
import 'dart:math';

import '../utils/locale_helper.dart';

/// UserStatistics tracks all user engagement metrics and progress data.
///
/// This model provides insights into user behavior and generates
/// encouraging messages based on performance.
class UserStatistics {
  static const int totalQuranAyahsInMushaf = 6236;

  /// Total number of interruptions shown
  final int totalInterruptions;

  /// Number of times user chose to close the app
  final int timesClosedApp;

  /// Number of times user continued to the app
  final int timesContinued;

  /// Map of content IDs to view counts
  final Map<String, int> contentViewed;

  /// Current consecutive day streak
  final int currentStreak;

  /// Longest streak achieved
  final int longestStreak;

  /// Date when statistics were last reset
  final DateTime lastResetDate;

  /// Weekly data for the last 7 days (day index -> interruption count)
  final Map<String, int> weeklyData;

  /// Weekly close data for the last 7 days (day index -> close count)
  final Map<String, int> weeklyClosedData;

  /// Total time saved in seconds (estimated)
  final int totalTimeSavedSeconds;

  /// Total Quran ayahs read (explicit native counter; includes repeats).
  final int quranAyahsReadTotal;

  /// Weekly Quran ayah reads for the last 7 days (day index -> ayah count).
  final Map<String, int> weeklyQuranAyahsReadData;

  /// Per-ayah read counters (key format: "surah:ayah"), used for accurate unique/repeated stats.
  final Map<String, int> quranAyahViewed;

  /// Schema version for quranAyahViewed reliability.
  /// 0 = legacy/untrusted map, 1 = native span-based per-ayah tracking.
  final int quranAyahTrackingVersion;

  /// Last activity date
  final DateTime? lastActivityDate;

  /// Creates new UserStatistics
  const UserStatistics({
    this.totalInterruptions = 0,
    this.timesClosedApp = 0,
    this.timesContinued = 0,
    this.contentViewed = const {},
    this.currentStreak = 0,
    this.longestStreak = 0,
    required this.lastResetDate,
    this.weeklyData = const {},
    this.weeklyClosedData = const {},
    this.totalTimeSavedSeconds = 0,
    this.quranAyahsReadTotal = 0,
    this.weeklyQuranAyahsReadData = const {},
    this.quranAyahViewed = const {},
    this.quranAyahTrackingVersion = 0,
    this.lastActivityDate,
  });

  /// Creates default statistics
  factory UserStatistics.initial() {
    return UserStatistics(
      totalInterruptions: 0,
      timesClosedApp: 0,
      timesContinued: 0,
      contentViewed: const {},
      currentStreak: 0,
      longestStreak: 0,
      lastResetDate: DateTime.now(),
      weeklyData: const {},
      weeklyClosedData: const {},
      totalTimeSavedSeconds: 0,
      quranAyahsReadTotal: 0,
      weeklyQuranAyahsReadData: const {},
      quranAyahViewed: const {},
      quranAyahTrackingVersion: 0,
      lastActivityDate: null,
    );
  }

  /// Creates UserStatistics from JSON map
  factory UserStatistics.fromJson(Map<String, dynamic> json) {
    return UserStatistics(
      totalInterruptions: json['totalInterruptions'] as int? ?? 0,
      timesClosedApp: json['timesClosedApp'] as int? ?? 0,
      timesContinued: json['timesContinued'] as int? ?? 0,
      contentViewed:
          (json['contentViewed'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, v as int),
          ) ??
          const {},
      currentStreak: json['currentStreak'] as int? ?? 0,
      longestStreak: json['longestStreak'] as int? ?? 0,
      lastResetDate: json['lastResetDate'] != null
          ? DateTime.parse(json['lastResetDate'] as String)
          : DateTime.now(),
      weeklyData:
          (json['weeklyData'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, v as int),
          ) ??
          const {},
      weeklyClosedData:
          (json['weeklyClosedData'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, v as int),
          ) ??
          const {},
      totalTimeSavedSeconds: json['totalTimeSavedSeconds'] as int? ?? 0,
      quranAyahsReadTotal: json['quranAyahsReadTotal'] as int? ?? 0,
      weeklyQuranAyahsReadData:
          (json['weeklyQuranAyahsReadData'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, v as int),
          ) ??
          const {},
      quranAyahViewed:
          (json['quranAyahViewed'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, v as int),
          ) ??
          const {},
      quranAyahTrackingVersion: json['quranAyahTrackingVersion'] as int? ?? 0,
      lastActivityDate: json['lastActivityDate'] != null
          ? DateTime.tryParse(json['lastActivityDate'] as String)
          : null,
    );
  }

  /// Creates UserStatistics from JSON string
  factory UserStatistics.fromJsonString(String jsonString) {
    return UserStatistics.fromJson(
      json.decode(jsonString) as Map<String, dynamic>,
    );
  }

  /// Converts UserStatistics to JSON map
  Map<String, dynamic> toJson() {
    return {
      'totalInterruptions': totalInterruptions,
      'timesClosedApp': timesClosedApp,
      'timesContinued': timesContinued,
      'contentViewed': contentViewed,
      'currentStreak': currentStreak,
      'longestStreak': longestStreak,
      'lastResetDate': lastResetDate.toIso8601String(),
      'weeklyData': weeklyData,
      'weeklyClosedData': weeklyClosedData,
      'totalTimeSavedSeconds': totalTimeSavedSeconds,
      'quranAyahsReadTotal': quranAyahsReadTotal,
      'weeklyQuranAyahsReadData': weeklyQuranAyahsReadData,
      'quranAyahViewed': quranAyahViewed,
      'quranAyahTrackingVersion': quranAyahTrackingVersion,
      'lastActivityDate': lastActivityDate?.toIso8601String(),
    };
  }

  /// Converts UserStatistics to JSON string
  String toJsonString() => json.encode(toJson());

  /// Creates a copy with the given fields replaced
  UserStatistics copyWith({
    int? totalInterruptions,
    int? timesClosedApp,
    int? timesContinued,
    Map<String, int>? contentViewed,
    int? currentStreak,
    int? longestStreak,
    DateTime? lastResetDate,
    Map<String, int>? weeklyData,
    Map<String, int>? weeklyClosedData,
    int? totalTimeSavedSeconds,
    int? quranAyahsReadTotal,
    Map<String, int>? weeklyQuranAyahsReadData,
    Map<String, int>? quranAyahViewed,
    int? quranAyahTrackingVersion,
    DateTime? lastActivityDate,
  }) {
    return UserStatistics(
      totalInterruptions: totalInterruptions ?? this.totalInterruptions,
      timesClosedApp: timesClosedApp ?? this.timesClosedApp,
      timesContinued: timesContinued ?? this.timesContinued,
      contentViewed: contentViewed ?? this.contentViewed,
      currentStreak: currentStreak ?? this.currentStreak,
      longestStreak: longestStreak ?? this.longestStreak,
      lastResetDate: lastResetDate ?? this.lastResetDate,
      weeklyData: weeklyData ?? this.weeklyData,
      weeklyClosedData: weeklyClosedData ?? this.weeklyClosedData,
      totalTimeSavedSeconds:
          totalTimeSavedSeconds ?? this.totalTimeSavedSeconds,
      quranAyahsReadTotal: quranAyahsReadTotal ?? this.quranAyahsReadTotal,
      weeklyQuranAyahsReadData:
          weeklyQuranAyahsReadData ?? this.weeklyQuranAyahsReadData,
      quranAyahViewed: quranAyahViewed ?? this.quranAyahViewed,
      quranAyahTrackingVersion:
          quranAyahTrackingVersion ?? this.quranAyahTrackingVersion,
      lastActivityDate: lastActivityDate ?? this.lastActivityDate,
    );
  }

  /// Record an interruption event
  ///
  /// [closedApp] - true if user closed the app, false if they continued
  /// [contentId] - ID of the content that was shown
  /// [estimatedTimeSaved] - estimated seconds of distraction time saved
  UserStatistics recordInterruption({
    required bool closedApp,
    String? contentId,
    int estimatedTimeSaved = 300, // Default 5 minutes
  }) {
    final now = DateTime.now();
    final todayKey = _dateToKey(now);

    // Update weekly data
    final newWeeklyData = Map<String, int>.from(weeklyData);
    newWeeklyData[todayKey] = (newWeeklyData[todayKey] ?? 0) + 1;

    // Update weekly closed data
    final newWeeklyClosedData = Map<String, int>.from(weeklyClosedData);
    if (closedApp) {
      newWeeklyClosedData[todayKey] = (newWeeklyClosedData[todayKey] ?? 0) + 1;
    }

    // Clean up old weekly data (keep only last 7 days)
    final sevenDaysAgo = now.subtract(const Duration(days: 7));
    newWeeklyData.removeWhere((key, _) {
      final keyDate = _keyToDate(key);
      return keyDate != null && keyDate.isBefore(sevenDaysAgo);
    });
    newWeeklyClosedData.removeWhere((key, _) {
      final keyDate = _keyToDate(key);
      return keyDate != null && keyDate.isBefore(sevenDaysAgo);
    });

    // Update content viewed
    final newContentViewed = Map<String, int>.from(contentViewed);
    var quranAyahDelta = 0;
    final newQuranAyahViewed = Map<String, int>.from(quranAyahViewed);
    var newQuranAyahTrackingVersion = quranAyahTrackingVersion;
    if (contentId != null) {
      newContentViewed[contentId] = (newContentViewed[contentId] ?? 0) + 1;
      if (_isQuranKey(contentId)) {
        quranAyahDelta = 1;
        final parsed = _parseSurahAyah(contentId);
        if (parsed != null) {
          final ayahKey = '${parsed.$1}:${parsed.$2}';
          newQuranAyahViewed[ayahKey] = (newQuranAyahViewed[ayahKey] ?? 0) + 1;
          newQuranAyahTrackingVersion = max(newQuranAyahTrackingVersion, 1);
        }
      }
    }

    final newWeeklyQuranAyahsReadData = Map<String, int>.from(
      weeklyQuranAyahsReadData,
    );
    if (quranAyahDelta > 0) {
      newWeeklyQuranAyahsReadData[todayKey] =
          (newWeeklyQuranAyahsReadData[todayKey] ?? 0) + quranAyahDelta;
    }
    newWeeklyQuranAyahsReadData.removeWhere((key, _) {
      final keyDate = _keyToDate(key);
      return keyDate != null && keyDate.isBefore(sevenDaysAgo);
    });

    // Calculate streak
    int newStreak = currentStreak;
    int newLongestStreak = longestStreak;

    if (lastActivityDate != null) {
      final daysSinceLastActivity = now.difference(lastActivityDate!).inDays;
      if (daysSinceLastActivity == 1) {
        // Consecutive day
        newStreak = currentStreak + 1;
      } else if (daysSinceLastActivity > 1) {
        // Streak broken
        newStreak = 1;
      }
      // Same day - streak stays the same
    } else {
      newStreak = 1;
    }

    if (newStreak > newLongestStreak) {
      newLongestStreak = newStreak;
    }

    return copyWith(
      totalInterruptions: totalInterruptions + 1,
      timesClosedApp: closedApp ? timesClosedApp + 1 : timesClosedApp,
      timesContinued: closedApp ? timesContinued : timesContinued + 1,
      contentViewed: newContentViewed,
      currentStreak: newStreak,
      longestStreak: newLongestStreak,
      weeklyData: newWeeklyData,
      weeklyClosedData: newWeeklyClosedData,
      totalTimeSavedSeconds: closedApp
          ? totalTimeSavedSeconds + estimatedTimeSaved
          : totalTimeSavedSeconds,
      quranAyahsReadTotal: quranAyahsReadTotal + quranAyahDelta,
      weeklyQuranAyahsReadData: newWeeklyQuranAyahsReadData,
      quranAyahViewed: newQuranAyahViewed,
      quranAyahTrackingVersion: newQuranAyahTrackingVersion,
      lastActivityDate: now,
    );
  }

  /// Reset statistics (for weekly/monthly reset)
  UserStatistics reset() {
    return UserStatistics(
      totalInterruptions: 0,
      timesClosedApp: 0,
      timesContinued: 0,
      contentViewed: const {},
      currentStreak: currentStreak, // Keep streak
      longestStreak: longestStreak, // Keep longest streak
      lastResetDate: DateTime.now(),
      weeklyData: const {},
      weeklyClosedData: const {},
      totalTimeSavedSeconds: 0,
      quranAyahsReadTotal: 0,
      weeklyQuranAyahsReadData: const {},
      quranAyahViewed: const {},
      quranAyahTrackingVersion: 0,
      lastActivityDate: lastActivityDate,
    );
  }

  // ========== Computed Properties ==========

  /// Close rate as a percentage (0-100)
  double get closeRate {
    if (totalInterruptions == 0) return 0;
    return (timesClosedApp / totalInterruptions) * 100;
  }

  /// Close rate as a formatted string
  String get closeRateFormatted {
    return '${closeRate.toStringAsFixed(0)}%';
  }

  /// Total unique content pieces viewed
  int get uniqueContentViewed => contentViewed.length;

  /// Total time saved as formatted string
  String get totalTimeSavedFormatted {
    final hours = totalTimeSavedSeconds ~/ 3600;
    final minutes = (totalTimeSavedSeconds % 3600) ~/ 60;

    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes}m';
  }

  /// Get interruption count for today
  int get todayInterruptions {
    final todayKey = _dateToKey(DateTime.now());
    return weeklyData[todayKey] ?? 0;
  }

  /// Get weekly total interruptions
  int get weeklyTotalInterruptions {
    return weeklyData.values.fold(0, (sum, count) => sum + count);
  }

  /// Weekly times closed app (actual count from weeklyClosedData)
  int get weeklyTimesClosedApp {
    return weeklyClosedData.values.fold(0, (sum, count) => sum + count);
  }

  /// Weekly close rate (based on actual weekly data)
  double get weeklyCloseRate {
    final weeklyTotal = weeklyTotalInterruptions;
    if (weeklyTotal == 0) return 0;
    return (weeklyTimesClosedApp / weeklyTotal) * 100;
  }

  /// Weekly close rate as formatted string
  String get weeklyCloseRateFormatted {
    return '${weeklyCloseRate.toStringAsFixed(0)}%';
  }

  /// Weekly unique content viewed (content viewed this week)
  int get weeklyUniqueContentViewed {
    // For now, return total since we don't track content by date
    // A future enhancement would track content views with timestamps
    return uniqueContentViewed;
  }

  /// Total unique Quran ayahs read from content view keys.
  /// This deduplicates repeated displays of the same ayah.
  int get quranAyahsRead {
    if (_hasTrustedQuranAyahMap) {
      // Keep historical totals intact for legacy users while only counting repeats
      // from the new trusted map.
      final legacyBase = max(0, quranAyahsReadTotal - _trackedQuranAyahTotal);
      return legacyBase + quranAyahViewed.length;
    }
    if (quranAyahsReadTotal > 0) {
      // Legacy totals without trusted per-ayah tracking: treat as unique to avoid false repeats.
      return quranAyahsReadTotal;
    }
    if (quranAyahViewed.isNotEmpty) {
      return quranAyahViewed.length;
    }
    final uniqueAyahs = <String>{};

    for (final key in contentViewed.keys) {
      if (!_isQuranKey(key)) continue;

      final parsed = _parseSurahAyah(key);
      if (parsed != null) {
        uniqueAyahs.add('${parsed.$1}:${parsed.$2}');
      } else {
        // Legacy/unknown Quran keys still count as one unique entry.
        uniqueAyahs.add(key);
      }
    }

    return uniqueAyahs.length;
  }

  /// Total Quran ayah reads (includes repeated reads).
  int get totalQuranAyahReads {
    if (quranAyahsReadTotal > 0) {
      return quranAyahsReadTotal;
    }
    if (quranAyahViewed.isNotEmpty) {
      return _trackedQuranAyahTotal;
    }
    return contentViewed.entries
        .where((entry) => _isQuranKey(entry.key))
        .fold(0, (sum, entry) => sum + entry.value);
  }

  /// Weekly Quran ayah reads.
  int get weeklyQuranAyahsRead {
    return weeklyQuranAyahsReadData.values.fold(0, (sum, count) => sum + count);
  }

  /// Repeated Quran reads (total reads minus unique ayahs).
  int get repeatedQuranAyahReads {
    return max(0, totalQuranAyahReads - quranAyahsRead);
  }

  int get _trackedQuranAyahTotal {
    return quranAyahViewed.values.fold(0, (sum, count) => sum + count);
  }

  bool get _hasTrustedQuranAyahMap {
    return quranAyahTrackingVersion >= 1 && quranAyahViewed.isNotEmpty;
  }

  /// Completion rate of Quran ayahs based on unique ayahs read.
  double get quranCompletionRate {
    if (totalQuranAyahsInMushaf <= 0) return 0;
    return (quranAyahsRead / totalQuranAyahsInMushaf) * 100;
  }

  /// Quran completion as formatted percentage.
  String get quranCompletionRateFormatted {
    return '${quranCompletionRate.toStringAsFixed(1)}%';
  }

  /// Generate an encouraging message based on performance
  String get encouragementMessage {
    final isArabic = LocaleHelper.isArabic;
    final random = Random();

    if (totalInterruptions == 0) {
      final messages = isArabic
          ? [
              'بسم الله، نبدأ رحلتك 💪',
              'حصنك بانتظارك، يلا نبدأ!',
              'توكل على الله وانطلق 🚀',
              'أول خطوة في طريق الخير 🌟',
              'استعن بالله وابدأ!',
            ]
          : [
              'Bismillah, start your journey 💪',
              'Your fortress awaits, let\'s begin!',
              'Put your trust in Allah and go 🚀',
              'First step on a blessed path 🌟',
              'Seek Allah\'s help and start!',
            ];
      return messages[random.nextInt(messages.length)];
    }

    List<String> messages;

    if (closeRate >= 80) {
      messages = isArabic
          ? [
              'ماشاء الله عليك! 🔥',
              'بارك الله فيك! مستوى عالي 💯',
              'تبارك الرحمن! كمّل 👏',
              'الله يثبتك! أداء رائع 🏆',
              'حصنك قوي ماشاء الله 💪',
            ]
          : [
              "Masha'Allah! You're glowing 🔥",
              'Barak Allahu feek! Top level 💯',
              'Subhan Allah! Keep going 👏',
              'May Allah keep you steady! 🏆',
              "Your fortress is strong, Masha'Allah 💪",
            ];
    } else if (closeRate >= 60) {
      messages = isArabic
          ? [
              'الحمدلله، ماشي تمام 👍',
              'بارك الله في جهودك ✨',
              'قربت من الهدف! كمّل 🎯',
              'يعطيك العافية! استمر 💪',
              'على الدرب الصحيح بإذن الله 🛤️',
            ]
          : [
              'Alhamdulillah, looking good 👍',
              'Barak Allah in your effort ✨',
              'Getting closer! Keep it up 🎯',
              'May Allah reward your effort 💪',
              'On the right path, in sha Allah 🛤️',
            ];
    } else if (closeRate >= 40) {
      messages = isArabic
          ? [
              'كل خطوة خير، الحمدلله 📈',
              'أنت تتحسن بإذن الله!',
              'لا تستعجل، التوفيق من الله 👌',
              'كل مجهود يُكتب لك!',
              'اصبر وستُثمر إن شاء الله 🌱',
            ]
          : [
              'Every step is good, Alhamdulillah 📈',
              "You're improving, in sha Allah!",
              'No rush, success is from Allah 👌',
              'Every effort is counted!',
              'Be patient, it will bloom in sha Allah 🌱',
            ];
    } else if (closeRate >= 20) {
      messages = isArabic
          ? [
              'لا تيأس، الله معك 💫',
              'بكرة أحلى بإذن الله',
              'خطوة خطوة، والتوفيق بيد الله 🤲',
              'الله يعينك، واصل!',
              'جرّب مرة ثانية، ما تفقد الأمل 🔄',
            ]
          : [
              "Don't lose hope, Allah is with you 💫",
              'Tomorrow will be better, in sha Allah',
              'Step by step, trust in Allah 🤲',
              'May Allah help you, keep going!',
              'Try again, never lose hope 🔄',
            ];
    } else {
      messages = isArabic
          ? [
              'لا تقنط من رحمة الله 🤝',
              'إن مع العسر يسرًا ☀️',
              'ارفق بنفسك، والله رحيم!',
              'كل يوم بداية جديدة بإذن الله 🌅',
              'الله معك، توكل عليه ❤️',
            ]
          : [
              "Never despair of Allah's mercy 🤝",
              'With hardship comes ease ☀️',
              'Be gentle with yourself, Allah is merciful!',
              'Every day is a new start, in sha Allah 🌅',
              'Allah is with you, trust in Him ❤️',
            ];
    }

    return messages[random.nextInt(messages.length)];
  }

  // ========== Helper Methods ==========

  String _dateToKey(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  DateTime? _keyToDate(String key) {
    try {
      final parts = key.split('-');
      if (parts.length != 3) return null;
      return DateTime(
        int.parse(parts[0]),
        int.parse(parts[1]),
        int.parse(parts[2]),
      );
    } catch (_) {
      return null;
    }
  }

  bool _isQuranKey(String key) {
    return key.startsWith('q_') || key.startsWith('quran_');
  }

  (int, int)? _parseSurahAyah(String key) {
    final parts = key.split('_');
    if (parts.length < 3) return null;

    final surah = int.tryParse(parts[1]);
    final ayah = int.tryParse(parts[2]);
    if (surah == null || ayah == null || surah <= 0 || ayah <= 0) {
      return null;
    }
    return (surah, ayah);
  }

  /// Get weekly data as list for chart display
  List<int> get weeklyChartData {
    final now = DateTime.now();
    final data = <int>[];

    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final key = _dateToKey(date);
      data.add(weeklyData[key] ?? 0);
    }

    return data;
  }

  @override
  String toString() {
    return 'UserStatistics(total: $totalInterruptions, closeRate: $closeRateFormatted, streak: $currentStreak)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserStatistics &&
        other.totalInterruptions == totalInterruptions &&
        other.timesClosedApp == timesClosedApp &&
        other.currentStreak == currentStreak;
  }

  @override
  int get hashCode {
    return Object.hash(totalInterruptions, timesClosedApp, currentStreak);
  }
}
