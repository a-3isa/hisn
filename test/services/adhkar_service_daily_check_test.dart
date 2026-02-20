import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/models/adhkar_category.dart';
import 'package:hisn/services/adhkar_service.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

AdhkarItem _item({
  required String id,
  required int categoryId,
  required bool isComplete,
}) {
  return AdhkarItem(
    id: id,
    categoryId: categoryId,
    arabic: 'test',
    repeatCount: 1,
    currentCount: isComplete ? 1 : 0,
  );
}

void main() {
  group('AdhkarService Daily Check Sync', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    tearDown(() async {
      await StorageService.resetForTesting();
    });

    test('category 1 writes morning key when all complete', () async {
      final service = AdhkarService();
      final date = DateTime(2026, 2, 19);
      final items = [
        _item(id: 'a', categoryId: 1, isComplete: true),
        _item(id: 'b', categoryId: 1, isComplete: true),
      ];

      await service.syncDailyCheckCompletionForCategory(
        categoryId: 1,
        items: items,
        now: date,
      );

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getBool('daily_check_completed_2026-02-19_morning_adhkar'),
        isTrue,
      );
    });

    test('category 2 writes evening key when all complete', () async {
      final service = AdhkarService();
      final date = DateTime(2026, 2, 19);
      final items = [
        _item(id: 'a', categoryId: 2, isComplete: true),
        _item(id: 'b', categoryId: 2, isComplete: true),
      ];

      await service.syncDailyCheckCompletionForCategory(
        categoryId: 2,
        items: items,
        now: date,
      );

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getBool('daily_check_completed_2026-02-19_evening_adhkar'),
        isTrue,
      );
    });

    test('incomplete items do not write daily check key', () async {
      final service = AdhkarService();
      final date = DateTime(2026, 2, 19);
      final items = [
        _item(id: 'a', categoryId: 1, isComplete: true),
        _item(id: 'b', categoryId: 1, isComplete: false),
      ];

      await service.syncDailyCheckCompletionForCategory(
        categoryId: 1,
        items: items,
        now: date,
      );

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getBool('daily_check_completed_2026-02-19_morning_adhkar'),
        isNull,
      );
    });

    test('non-target category does not write daily check key', () async {
      final service = AdhkarService();
      final date = DateTime(2026, 2, 19);
      final items = [
        _item(id: 'a', categoryId: 3, isComplete: true),
        _item(id: 'b', categoryId: 3, isComplete: true),
      ];

      await service.syncDailyCheckCompletionForCategory(
        categoryId: 3,
        items: items,
        now: date,
      );

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getBool('daily_check_completed_2026-02-19_morning_adhkar'),
        isNull,
      );
      expect(
        prefs.getBool('daily_check_completed_2026-02-19_evening_adhkar'),
        isNull,
      );
    });

    test('repeated sync is idempotent and remains true', () async {
      final service = AdhkarService();
      final date = DateTime(2026, 2, 19);
      final items = [
        _item(id: 'a', categoryId: 1, isComplete: true),
        _item(id: 'b', categoryId: 1, isComplete: true),
      ];

      await service.syncDailyCheckCompletionForCategory(
        categoryId: 1,
        items: items,
        now: date,
      );
      await service.syncDailyCheckCompletionForCategory(
        categoryId: 1,
        items: items,
        now: date,
      );

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getBool('daily_check_completed_2026-02-19_morning_adhkar'),
        isTrue,
      );
    });
  });
}
