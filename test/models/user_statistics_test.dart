// test/models/user_statistics_test.dart
// Tests for UserStatistics model

import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/models/user_statistics.dart';

void main() {
  group('UserStatistics Model Tests', () {
    test('Should create initial statistics with zero values', () {
      final stats = UserStatistics.initial();

      expect(stats.totalInterruptions, 0);
      expect(stats.timesClosedApp, 0);
      expect(stats.timesContinued, 0);
      expect(stats.currentStreak, 0);
      expect(stats.longestStreak, 0);
    });

    test('Should calculate close rate correctly', () {
      final stats = UserStatistics(
        totalInterruptions: 10,
        timesClosedApp: 7,
        timesContinued: 3,
        currentStreak: 0,
        longestStreak: 0,
        lastResetDate: DateTime.now(),
        contentViewed: const {},
        weeklyData: const {},
      );

      expect(stats.closeRate, 70.0);
    });

    test('Should return 0 close rate when no interruptions', () {
      final stats = UserStatistics.initial();

      expect(stats.closeRate, 0.0);
    });

    test('Should record interruption when closing app', () {
      var stats = UserStatistics.initial();

      stats = stats.recordInterruption(closedApp: true, contentId: 'quran_1');

      expect(stats.totalInterruptions, 1);
      expect(stats.timesClosedApp, 1);
      expect(stats.timesContinued, 0);
    });

    test('Should record interruption when continuing', () {
      var stats = UserStatistics.initial();

      stats = stats.recordInterruption(closedApp: false, contentId: 'hadith_1');

      expect(stats.totalInterruptions, 1);
      expect(stats.timesClosedApp, 0);
      expect(stats.timesContinued, 1);
    });

    test('Should calculate 100% close rate when always closing', () {
      final stats = UserStatistics(
        totalInterruptions: 5,
        timesClosedApp: 5,
        timesContinued: 0,
        currentStreak: 0,
        longestStreak: 0,
        lastResetDate: DateTime.now(),
        contentViewed: const {},
        weeklyData: const {},
      );

      expect(stats.closeRate, 100.0);
    });

    test('Should serialize to and from JSON', () {
      final original = UserStatistics(
        totalInterruptions: 10,
        timesClosedApp: 7,
        timesContinued: 3,
        currentStreak: 5,
        longestStreak: 10,
        lastResetDate: DateTime(2026, 1, 1),
        contentViewed: const {'quran': 5, 'hadith': 3, 'wisdom': 2},
        weeklyData: const {},
      );

      final json = original.toJson();
      final restored = UserStatistics.fromJson(json);

      expect(restored.totalInterruptions, original.totalInterruptions);
      expect(restored.timesClosedApp, original.timesClosedApp);
      expect(restored.timesContinued, original.timesContinued);
      expect(restored.currentStreak, original.currentStreak);
      expect(restored.longestStreak, original.longestStreak);
    });

    test('Should track content viewed counts', () {
      var stats = UserStatistics.initial();

      stats = stats.recordInterruption(closedApp: true, contentId: 'quran_1');
      stats = stats.recordInterruption(closedApp: true, contentId: 'quran_2');
      stats = stats.recordInterruption(closedApp: true, contentId: 'hadith_1');

      expect(stats.totalInterruptions, 3);
    });

    test('Should generate proper encouragement message', () {
      final highStats = UserStatistics(
        totalInterruptions: 10,
        timesClosedApp: 9,
        timesContinued: 1,
        lastResetDate: DateTime.now(),
      );

      final lowStats = UserStatistics(
        totalInterruptions: 10,
        timesClosedApp: 1,
        timesContinued: 9,
        lastResetDate: DateTime.now(),
      );

      expect(highStats.encouragementMessage, contains('Excellent'));
      expect(lowStats.encouragementMessage.isNotEmpty, true);
    });

    test('Should format time saved correctly', () {
      final stats = UserStatistics(
        totalTimeSavedSeconds: 3660, // 1 hour and 1 minute
        lastResetDate: DateTime.now(),
      );

      expect(stats.totalTimeSavedFormatted, '1h 1m');
    });

    test('Should reset while preserving streak', () {
      final original = UserStatistics(
        totalInterruptions: 100,
        timesClosedApp: 80,
        timesContinued: 20,
        currentStreak: 15,
        longestStreak: 30,
        lastResetDate: DateTime.now(),
      );

      final reset = original.reset();

      expect(reset.totalInterruptions, 0);
      expect(reset.currentStreak, 15); // Preserved
      expect(reset.longestStreak, 30); // Preserved
    });
  });
}
