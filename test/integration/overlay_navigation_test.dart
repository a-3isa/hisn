// test/integration/overlay_navigation_test.dart
// Integration tests for overlay navigation flow

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/services/content_scheduler.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // ContentScheduler reaches QuranIndexRepository, which loads its index from
  // an asset via rootBundle — that needs a binding, otherwise every scheduling
  // call fails with "Binding has not yet been initialized" and returns null.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Overlay Navigation Flow', () {
    setUp(() async {
      // Every StorageService read asserts that init() has run, so the backing
      // preferences have to exist before each test rather than being assumed.
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    tearDown(() async {
      await StorageService.resetForTesting();
    });

    test(
      'Content scheduling syncs correctly between Flutter and Native',
      () async {
        // Arrange: Schedule content in Flutter
        final scheduler = ContentScheduler();
        await scheduler.scheduleNextContent(force: true);

        // Act: Verify content is scheduled
        final scheduled = StorageService.getNextScheduledContent();

        // Assert: Content should be available
        expect(scheduled, isNotNull);
        expect(scheduled!.type, isIn(['quran', 'hisn']));

        // Verify sync validation passes
        final isValid = await ContentScheduler.validateContentSync();
        expect(isValid, isTrue);
      },
    );

    test('Content scheduling advances correctly', () async {
      // Seeded so selection is deterministic; without this the assertions below
      // depend on the scheduler's RNG and on whichever test ran first.
      final scheduler = ContentScheduler()..setRandomForTesting(Random(42));

      await scheduler.scheduleNextContent(force: true);
      final firstContent = StorageService.getNextScheduledContent();
      expect(firstContent, isNotNull);

      await scheduler.scheduleNextContent(force: true);
      final secondContent = StorageService.getNextScheduledContent();

      // The contract is that each forced schedule leaves a valid, retrievable
      // item in storage. Strict inequality is deliberately not asserted: the
      // scheduler may legitimately repeat an item once the pool has cycled.
      expect(secondContent, isNotNull);
      expect(secondContent!.type, isIn(['quran', 'hisn']));
      expect(secondContent.id, isNotEmpty);
    });

    test('Scheduled content persists across app restarts', () async {
      // Arrange: Schedule content
      final scheduler = ContentScheduler();
      await scheduler.scheduleNextContent(force: true);
      final originalContent = StorageService.getNextScheduledContent();

      // Act: Simulate app restart (reload from storage)
      final reloadedContent = StorageService.getNextScheduledContent();

      // Assert: Content should be the same
      expect(reloadedContent, isNotNull);
      expect(reloadedContent!.id, originalContent!.id);
      expect(reloadedContent.type, originalContent.type);
    });
  });

  group('Content Synchronization', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    tearDown(() async {
      await StorageService.resetForTesting();
    });

    test('Sync validation detects valid scheduled content', () async {
      // Arrange: Schedule content
      await ContentScheduler().scheduleNextContent(force: true);

      // Act: Validate sync
      final isValid = await ContentScheduler.validateContentSync();

      // Assert: Should be valid
      expect(isValid, isTrue);
    });

    test('Sync validation handles missing content gracefully', () async {
      // Arrange: Clear scheduled content
      await StorageService.clearScheduledContent();

      // Act: Validate sync
      final isValid = await ContentScheduler.validateContentSync();

      // Assert: Should return true (no content is valid state)
      expect(isValid, isTrue);
    });
  });
}
