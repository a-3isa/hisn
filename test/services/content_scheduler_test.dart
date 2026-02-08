// test/services/content_scheduler_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:hisn/services/content_scheduler.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('ContentScheduler', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp();
      Hive.init(tempDir.path);
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    tearDown(() async {
      await StorageService.resetForTesting();
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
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
