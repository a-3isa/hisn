// test/services/content_scheduler_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/services/content_scheduler.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('ContentScheduler', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    tearDown(() async {
      await StorageService.resetForTesting();
    });

    test('hasScheduledContent returns false when nothing scheduled', () {
      final scheduler = ContentScheduler();
      expect(scheduler.hasScheduledContent(), false);
    });

    test(
      'scheduleNextContent(force: true) completes without throwing',
      () async {
        final scheduler = ContentScheduler();
        await expectLater(
          scheduler.scheduleNextContent(force: true),
          completes,
        );
      },
    );

    test('refillOnly does not mutate Quran cursor keys', () async {
      SharedPreferences.setMockInitialValues({
        'flutter.quran_content_index': 17,
        'flutter.quran_last_displayed_index': 16,
      });
      await StorageService.resetForTesting();
      await StorageService.init();

      final scheduler = ContentScheduler();
      await scheduler.scheduleNextContent(force: true, refillOnly: true);

      expect(StorageService.getQuranPrefetchIndex(), 17);
      expect(StorageService.getLastDisplayedQuranIndex(), 16);
    });

    test('advanceQuranPositionOnce remains a no-op', () async {
      SharedPreferences.setMockInitialValues({
        'flutter.quran_content_index': 42,
        'flutter.quran_last_displayed_index': 41,
      });
      await StorageService.resetForTesting();
      await StorageService.init();

      final scheduler = ContentScheduler();
      await scheduler.advanceQuranPositionOnce(2, 255);

      expect(StorageService.getQuranPrefetchIndex(), 42);
      expect(StorageService.getLastDisplayedQuranIndex(), 41);
    });
  });
}
