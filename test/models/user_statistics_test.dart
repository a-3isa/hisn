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

      stats = stats.recordInterruption(closedApp: false, contentId: 'quran_1');

      expect(stats.totalInterruptions, 1);
      expect(stats.timesClosedApp, 0);
      expect(stats.timesContinued, 1);
      expect(stats.totalTimeSavedSeconds, 0);
    });

    test('Should update weekly counters and time saved when app is closed', () {
      var stats = UserStatistics.initial();

      stats = stats.recordInterruption(closedApp: true, contentId: 'q_2_255');

      expect(stats.totalInterruptions, 1);
      expect(stats.weeklyTotalInterruptions, 1);
      expect(stats.weeklyTimesClosedApp, 1);
      expect(stats.totalTimeSavedSeconds, 300);
      expect(stats.contentViewed['q_2_255'], 1);
      expect(stats.lastActivityDate, isNotNull);
    });

    test('Should calculate weekly aggregates from weekly maps', () {
      final stats = UserStatistics(
        totalInterruptions: 12,
        timesClosedApp: 5,
        timesContinued: 7,
        lastResetDate: DateTime(2026, 1, 1),
        weeklyData: const {'2026-02-15': 4, '2026-02-16': 3},
        weeklyClosedData: const {'2026-02-15': 2, '2026-02-16': 1},
      );

      expect(stats.weeklyTotalInterruptions, 7);
      expect(stats.weeklyTimesClosedApp, 3);
      expect(stats.weeklyCloseRateFormatted, '43%');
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
        contentViewed: const {'quran': 5, 'supplication': 3},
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

    test('Should deserialize weeklyClosedData and time saved fields', () {
      final restored = UserStatistics.fromJson({
        'totalInterruptions': 5,
        'timesClosedApp': 3,
        'timesContinued': 2,
        'lastResetDate': DateTime(2026, 2, 1).toIso8601String(),
        'weeklyData': {'2026-02-20': 2, '2026-02-21': 3},
        'weeklyClosedData': {'2026-02-20': 1, '2026-02-21': 2},
        'totalTimeSavedSeconds': 900,
      });

      expect(restored.weeklyTotalInterruptions, 5);
      expect(restored.weeklyTimesClosedApp, 3);
      expect(restored.totalTimeSavedSeconds, 900);
    });

    test('Should track content viewed counts', () {
      var stats = UserStatistics.initial();

      stats = stats.recordInterruption(closedApp: true, contentId: 'quran_1');
      stats = stats.recordInterruption(closedApp: true, contentId: 'quran_2');
      stats = stats.recordInterruption(closedApp: true, contentId: 'quran_1');

      expect(stats.totalInterruptions, 3);
    });

    test('Should count unique Quran ayahs read instead of repeat views', () {
      final stats = UserStatistics(
        totalInterruptions: 6,
        timesClosedApp: 3,
        timesContinued: 3,
        lastResetDate: DateTime.now(),
        contentViewed: const {
          'q_2_255': 3,
          'q_1_1': 2,
          'quran_2_255': 1, // same ayah as q_2_255 (legacy prefix)
          's_adhkar_12': 4,
        },
      );

      expect(stats.quranAyahsRead, 2);
    });

    test(
      'Should expose total, repeated, and completion Quran ayah metrics',
      () {
        final stats = UserStatistics(
          lastResetDate: DateTime.now(),
          contentViewed: const {'q_2_255': 3, 'q_1_1': 2, 's_adhkar_12': 4},
        );

        expect(stats.totalQuranAyahReads, 5);
        expect(stats.quranAyahsRead, 2);
        expect(stats.repeatedQuranAyahReads, 3);
        expect(stats.quranCompletionRate, closeTo((2 / 6236) * 100, 0.0001));
        expect(stats.quranCompletionRateFormatted, isNotEmpty);
      },
    );

    test('Should avoid false repeated ayahs for legacy untrusted map data', () {
      final stats = UserStatistics(
        lastResetDate: DateTime.now(),
        quranAyahsReadTotal: 12,
        quranAyahViewed: const {'2:255': 3, '2:256': 3},
        quranAyahTrackingVersion: 0,
      );

      expect(stats.totalQuranAyahReads, 12);
      expect(stats.quranAyahsRead, 12);
      expect(stats.repeatedQuranAyahReads, 0);
    });

    test('Should compute repeated ayahs from trusted per-ayah map only', () {
      final stats = UserStatistics(
        lastResetDate: DateTime.now(),
        quranAyahsReadTotal: 20,
        quranAyahViewed: const {'2:255': 2, '2:256': 1},
        quranAyahTrackingVersion: 1,
      );

      expect(stats.totalQuranAyahReads, 20);
      expect(stats.quranAyahsRead, 19);
      expect(stats.repeatedQuranAyahReads, 1);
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

      expect(highStats.encouragementMessage.isNotEmpty, true);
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
