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

    test('scheduleNextContent(force: true) completes without throwing', () async {
      final scheduler = ContentScheduler();
      await expectLater(
        scheduler.scheduleNextContent(force: true),
        completes,
      );
    });
  });
}
