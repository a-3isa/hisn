// test/services/database_service_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/services/database_service.dart';

void main() {
  group('DatabaseService', () {
    test('clearCache does not throw', () {
      final db = DatabaseService();
      expect(() => db.clearCache(), returnsNormally);
    });

    test('getCacheStats returns expected structure', () {
      final db = DatabaseService();
      final stats = db.getCacheStats();
      expect(stats, isA<Map<String, dynamic>>());
      expect(stats, contains('adhkarCache'));
      expect(stats, isNot(contains('pageCache')));
      expect(stats, isNot(contains('surahCache')));
      expect(stats['adhkarCache'], isA<Map>());
      expect(
        (stats['adhkarCache'] as Map).keys,
        containsAll(['size', 'maxSize', 'hits', 'misses', 'hitRate']),
      );
    });

    test('retryInitialization does not throw', () {
      final db = DatabaseService();
      expect(() => db.retryInitialization(), returnsNormally);
    });

    test('clearCache then getCacheStats shows zero sizes', () {
      final db = DatabaseService();
      db.clearCache();
      final stats = db.getCacheStats();
      expect((stats['adhkarCache'] as Map)['size'], 0);
    });
  });
}
