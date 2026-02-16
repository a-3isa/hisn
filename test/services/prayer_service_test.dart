// test/services/prayer_service_test.dart
// Tests for PrayerService

import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/services/prayer_service.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:hisn/models/prayer_time_settings.dart';
import 'package:hisn/models/prayer_record.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('PrayerService Tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    tearDown(() async {
      await StorageService.resetForTesting();
    });

    test('getTodayPrayerTimes returns null when prayer tracking is disabled', () async {
      final service = PrayerService();
      
      // Set prayer tracking to disabled
      const settings = PrayerTimeSettings(
        enabled: false,
        latitude: 21.4225,
        longitude: 39.8262,
        calculationMethod: 'muslim_world_league',
        madhab: 'shafi',
      );
      await StorageService.savePrayerSettings(settings);

      final prayerTimes = await service.getTodayPrayerTimes();
      expect(prayerTimes, isNull);
    });

    test('getTodayPrayerTimes returns PrayerTimes when enabled', () async {
      final service = PrayerService();
      
      // Set prayer tracking to enabled with Mecca coordinates
      const settings = PrayerTimeSettings(
        enabled: true,
        latitude: 21.4225,
        longitude: 39.8262,
        calculationMethod: 'muslim_world_league',
        madhab: 'shafi',
      );
      await StorageService.savePrayerSettings(settings);

      final prayerTimes = await service.getTodayPrayerTimes();
      expect(prayerTimes, isNotNull);
      expect(prayerTimes!.fajr, isNotNull);
      expect(prayerTimes.dhuhr, isNotNull);
      expect(prayerTimes.asr, isNotNull);
      expect(prayerTimes.maghrib, isNotNull);
      expect(prayerTimes.isha, isNotNull);
    });

    test('getPrayerTimesForDate returns PrayerTimes for specific date', () async {
      final service = PrayerService();
      
      const settings = PrayerTimeSettings(
        enabled: true,
        latitude: 21.4225,
        longitude: 39.8262,
        calculationMethod: 'muslim_world_league',
        madhab: 'shafi',
      );
      await StorageService.savePrayerSettings(settings);

      final targetDate = DateTime(2026, 2, 16);
      final prayerTimes = await service.getPrayerTimesForDate(targetDate);
      
      expect(prayerTimes, isNotNull);
      expect(prayerTimes!.fajr.year, equals(2026));
      expect(prayerTimes.fajr.month, equals(2));
      expect(prayerTimes.fajr.day, equals(16));
    });

    test('getNextPrayer returns next upcoming prayer', () async {
      final service = PrayerService();
      
      const settings = PrayerTimeSettings(
        enabled: true,
        latitude: 21.4225,
        longitude: 39.8262,
        calculationMethod: 'muslim_world_league',
        madhab: 'shafi',
      );
      await StorageService.savePrayerSettings(settings);

      final nextPrayer = await service.getNextPrayer();
      
      expect(nextPrayer, isNotNull);
      expect(nextPrayer!['name'], isA<PrayerName>());
      expect(nextPrayer['time'], isA<DateTime>());
      expect(nextPrayer['remaining'], isA<Duration>());
    });

    test('markPrayerCompleted saves prayer record', () async {
      final service = PrayerService();
      
      const settings = PrayerTimeSettings(
        enabled: true,
        latitude: 21.4225,
        longitude: 39.8262,
        calculationMethod: 'muslim_world_league',
        madhab: 'shafi',
      );
      await StorageService.savePrayerSettings(settings);

      await service.markPrayerCompleted(PrayerName.fajr);
      
      final isCompleted = await service.isPrayerCompletedToday(PrayerName.fajr);
      expect(isCompleted, isTrue);
    });

    test('isPrayerCompletedToday returns false for uncompleted prayer', () async {
      final service = PrayerService();
      
      const settings = PrayerTimeSettings(
        enabled: true,
        latitude: 21.4225,
        longitude: 39.8262,
        calculationMethod: 'muslim_world_league',
        madhab: 'shafi',
      );
      await StorageService.savePrayerSettings(settings);

      final isCompleted = await service.isPrayerCompletedToday(PrayerName.dhuhr);
      expect(isCompleted, isFalse);
    });

    test('getTodayPrayerStatus returns status for all prayers', () async {
      final service = PrayerService();
      
      const settings = PrayerTimeSettings(
        enabled: true,
        latitude: 21.4225,
        longitude: 39.8262,
        calculationMethod: 'muslim_world_league',
        madhab: 'shafi',
      );
      await StorageService.savePrayerSettings(settings);

      final status = await service.getTodayPrayerStatus();
      
      expect(status, isNotEmpty);
      expect(status.length, equals(5)); // Five daily prayers
      expect(status[PrayerName.fajr], isA<bool>());
      expect(status[PrayerName.dhuhr], isA<bool>());
      expect(status[PrayerName.asr], isA<bool>());
      expect(status[PrayerName.maghrib], isA<bool>());
      expect(status[PrayerName.isha], isA<bool>());
    });

    test('getPrayerStatistics returns statistics for date range', () async {
      final service = PrayerService();
      
      const settings = PrayerTimeSettings(
        enabled: true,
        latitude: 21.4225,
        longitude: 39.8262,
        calculationMethod: 'muslim_world_league',
        madhab: 'shafi',
      );
      await StorageService.savePrayerSettings(settings);

      // Mark some prayers as completed
      await service.markPrayerCompleted(PrayerName.fajr);
      await service.markPrayerCompleted(PrayerName.dhuhr);

      final stats = await service.getPrayerStatistics();
      
      expect(stats, isNotEmpty);
      expect(stats['total'], isA<int>());
      expect(stats['completed'], isA<int>());
      expect(stats['completionRate'], isA<int>());
      expect(stats['byPrayer'], isA<Map>());
    });

    test('syncPrayerTimesToNative completes without error', () async {
      final service = PrayerService();
      
      const settings = PrayerTimeSettings(
        enabled: true,
        latitude: 21.4225,
        longitude: 39.8262,
        calculationMethod: 'muslim_world_league',
        madhab: 'shafi',
      );
      await StorageService.savePrayerSettings(settings);

      // Should not throw
      await expectLater(
        service.syncPrayerTimesToNative(),
        completes,
      );
    });
  });
}
