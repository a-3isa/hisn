// test/services/firebase_service_test.dart
// Tests for FirebaseService

import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/services/firebase_service.dart';

void main() {
  group('FirebaseService Tests', () {
    test('FirebaseService is singleton', () {
      final instance1 = FirebaseService();
      final instance2 = FirebaseService();
      
      expect(instance1, equals(instance2));
      expect(identical(instance1, instance2), isTrue);
    });

    test('safeInitialize can be called multiple times without error', () async {
      final service = FirebaseService();
      
      // First initialization attempt
      await expectLater(
        service.safeInitialize(),
        completes,
      );
      
      // Second initialization should be idempotent
      await expectLater(
        service.safeInitialize(),
        completes,
      );
    });

    test('ensureHealthCheckTopicSubscribed completes without error when not initialized', () async {
      final service = FirebaseService();
      
      // Should complete without error even if not initialized
      await expectLater(
        service.ensureHealthCheckTopicSubscribed(),
        completes,
      );
    });

    // Note: Full Firebase initialization tests would require Firebase test setup
    // These tests focus on service structure and error handling
    // Integration tests would verify actual Firebase connectivity
  });
}
