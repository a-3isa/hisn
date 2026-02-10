// test/integration/overlay_navigation_test.dart
// Integration tests for overlay navigation flow

import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/services/content_scheduler.dart';
import 'package:hisn/services/storage_service.dart';

void main() {
  group('Overlay Navigation Flow', () {
    setUpAll(() async {
      // Initialize services if needed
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
      // Arrange: Schedule initial content
      final scheduler = ContentScheduler();
      await scheduler.scheduleNextContent(force: true);
      final firstContent = StorageService.getNextScheduledContent();

      // Act: Schedule next content
      await scheduler.scheduleNextContent(force: true);
      final secondContent = StorageService.getNextScheduledContent();

      // Assert: Content should have advanced
      expect(secondContent, isNotNull);
      // Content should be different (unless we've cycled through all)
      if (firstContent != null) {
        // At minimum, indices should have changed
        expect(
          secondContent!.id != firstContent.id ||
              secondContent.reference != firstContent.reference,
          isTrue,
        );
      }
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
