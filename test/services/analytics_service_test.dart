// test/services/analytics_service_test.dart
// Tests for AnalyticsService

import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/services/analytics_service.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AnalyticsService Tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    tearDown(() async {
      await StorageService.resetForTesting();
    });

    test('AnalyticsService is singleton', () {
      final instance1 = AnalyticsService();
      final instance2 = AnalyticsService();
      
      expect(instance1, equals(instance2));
      expect(identical(instance1, instance2), isTrue);
    });

    test('logOnboardingComplete completes without error', () {
      final service = AnalyticsService();
      
      expect(() => service.logOnboardingComplete(), returnsNormally);
    });

    test('logAppsSaved completes without error', () {
      final service = AnalyticsService();
      
      expect(() => service.logAppsSaved(5), returnsNormally);
    });

    test('logUserAction completes without error', () {
      final service = AnalyticsService();
      
      expect(
        () => service.logUserAction(
          action: 'close_app',
          contentId: 'quran_1:1',
        ),
        returnsNormally,
      );
    });

    test('logServiceHealthSnapshot completes without error', () {
      final service = AnalyticsService();
      
      expect(
        () => service.logServiceHealthSnapshot({
          'status': 'healthy',
          'uptime': 3600,
        }),
        returnsNormally,
      );
    });

    test('getReadingProgress returns progress summary', () {
      final service = AnalyticsService();
      
      final progress = service.getReadingProgress();
      
      expect(progress, isA<Map<String, int>>());
      expect(progress['ayahs_read'], isA<int>());
      expect(progress['thikr_read'], isA<int>());
      expect(progress['supplications'], isA<int>());
      expect(progress['total_content'], isA<int>());
      expect(progress['times_closed_app'], isA<int>());
      expect(progress['times_continued'], isA<int>());
    });

    test('timesClosedApp returns integer', () {
      final service = AnalyticsService();
      
      expect(service.timesClosedApp, isA<int>());
    });

    test('timesContinued returns integer', () {
      final service = AnalyticsService();
      
      expect(service.timesContinued, isA<int>());
    });

    test('ayahsRead returns integer', () {
      final service = AnalyticsService();
      
      expect(service.ayahsRead, isA<int>());
    });

    test('thikrRead returns integer', () {
      final service = AnalyticsService();
      
      expect(service.thikrRead, isA<int>());
    });

    test('getReadingProgress includes content viewed counts', () {
      final service = AnalyticsService();
      
      // Record some content views. UserStatistics is immutable, so each call
      // returns a new instance that has to be carried forward.
      var stats = StorageService.loadStatistics();
      stats = stats.recordInterruption(
        closedApp: false,
        contentId: 'quran_1:1',
      );
      stats = stats.recordInterruption(
        closedApp: false,
        contentId: 'supplication_1',
      );
      StorageService.saveStatistics(stats);
      
      final progress = service.getReadingProgress();
      
      expect(progress['total_content'], greaterThan(0));
    });
  });
}
