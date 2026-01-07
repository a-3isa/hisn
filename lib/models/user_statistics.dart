// lib/models/user_statistics.dart
// UserStatistics model for tracking user engagement and progress

import 'dart:convert';

/// UserStatistics tracks all user engagement metrics and progress data.
///
/// This model provides insights into user behavior and generates
/// encouraging messages based on performance.
class UserStatistics {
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
    if (contentId != null) {
      newContentViewed[contentId] = (newContentViewed[contentId] ?? 0) + 1;
    }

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

  /// Generate an encouraging message based on performance
  String get encouragementMessage {
    if (totalInterruptions == 0) {
      return "Start building your spiritual fortress today!";
    }

    if (closeRate >= 80) {
      return "ماشاء الله! Excellent self-control! You're building strong habits.";
    } else if (closeRate >= 60) {
      return "Great progress! Keep choosing what's beneficial.";
    } else if (closeRate >= 40) {
      return "You're on the right path. Every choice matters.";
    } else if (closeRate >= 20) {
      return "Small steps lead to big changes. Keep trying!";
    } else {
      return "Remember: لا تَقْنَطُوا - Never lose hope in Allah's mercy.";
    }
  }

  /// Get streak message
  String get streakMessage {
    if (currentStreak == 0) {
      return "Start your streak today!";
    } else if (currentStreak == 1) {
      return "Day 1 - Great start!";
    } else if (currentStreak < 7) {
      return "$currentStreak day streak! Keep going!";
    } else if (currentStreak < 30) {
      return "$currentStreak day streak! Amazing dedication!";
    } else {
      return "$currentStreak day streak! You're unstoppable!";
    }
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
