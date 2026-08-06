// test/services/frequency_manager_test.dart
// Tests for FrequencyManager with minute-based intervals

import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/services/frequency_manager.dart';

void main() {
  group('FrequencyManager Tests', () {
    late FrequencyManager manager;

    setUp(() {
      manager = FrequencyManager();
      // Ensure clean state
      manager.resetForTesting();
    });

    test('Always mode allows interrupts but throttles rapid repeats', () async {
      manager.initialize(0); // Always

      expect(manager.shouldInterrupt(), true);

      await manager.recordInterruption();

      // FrequencyManager deliberately applies a 10s anti-spam guard even in
      // "Always" mode, so that switching apps quickly cannot spam the overlay.
      expect(manager.shouldInterrupt(), false);
    });

    test('Should allow interrupt if first time (never interrupted)', () {
      manager.initialize(15); // 15 min interval

      // resetForTesting clears _lastInterruptionTime
      expect(manager.shouldInterrupt(), true);
    });

    test('Should status message reflect logic', () {
      manager.initialize(0);
      expect(manager.statusMessage, contains('every app open'));

      manager.initialize(15);
      manager.resetForTesting();
      // If never interrupted
      expect(manager.statusMessage, contains('Next app open'));
    });

    // Note: We cannot easily test time-elapsed logic without mocking DateTime.now()
    // or refactoring FrequencyManager to accept a Clock/Timer provider.
    // Ideally we would inject a clock, but for this refactor we'll skip
    // waiting-time unit tests unless we refactor the class to be testable.
    // However, we can basic structural tests.

    test('Initialize updates interval', () {
      manager.initialize(30);
      expect(manager.intervalMinutes, 30);

      manager.updateInterval(60);
      expect(manager.intervalMinutes, 60);
    });
  });
}
