// test/services/frequency_manager_test.dart
// Tests for FrequencyManager

import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/services/frequency_manager.dart';

void main() {
  group('FrequencyManager Tests', () {
    late FrequencyManager manager;

    setUp(() {
      manager = FrequencyManager();
    });

    test('Should allow unlimited interruptions when limit is 0', () {
      manager.initialize(0);
      manager.resetForTesting();

      expect(manager.shouldInterrupt(), true);
      manager.incrementCountSync();
      expect(manager.shouldInterrupt(), true);
      manager.incrementCountSync();
      expect(manager.shouldInterrupt(), true);
    });

    test('Should respect daily limit of 3', () {
      manager.initialize(3);
      manager.resetForTesting();

      expect(manager.shouldInterrupt(), true);
      manager.incrementCountSync();

      expect(manager.shouldInterrupt(), true);
      manager.incrementCountSync();

      expect(manager.shouldInterrupt(), true);
      manager.incrementCountSync();

      expect(manager.shouldInterrupt(), false);
    });

    test('Should return correct remaining count', () {
      manager.initialize(5);
      manager.resetForTesting();

      expect(manager.remainingInterruptions, 5);

      manager.incrementCountSync();
      expect(manager.remainingInterruptions, 4);

      manager.incrementCountSync();
      expect(manager.remainingInterruptions, 3);

      manager.incrementCountSync();
      expect(manager.remainingInterruptions, 2);
    });

    test('Should return -1 for unlimited mode', () {
      manager.initialize(0);

      expect(manager.remainingInterruptions, -1);
    });

    test('Should provide correct status message for unlimited', () {
      manager.initialize(0);

      expect(manager.statusMessage, contains('Every app open'));
    });

    test('Should provide correct status message with limit', () {
      manager.initialize(5);
      manager.resetForTesting();

      expect(manager.statusMessage, contains('5'));
      expect(manager.statusMessage, contains('remaining'));
    });

    test('Should update daily limit', () {
      manager.initialize(3);
      manager.resetForTesting();

      expect(manager.remainingInterruptions, 3);

      manager.updateDailyLimit(10);
      manager.resetForTesting();
      expect(manager.remainingInterruptions, 10);
    });

    test('Should report isUnlimited correctly', () {
      manager.initialize(0);
      expect(manager.isUnlimited, true);

      manager.initialize(5);
      expect(manager.isUnlimited, false);
    });

    test('Should report isLimitReached correctly', () {
      manager.initialize(2);
      manager.resetForTesting();

      expect(manager.isLimitReached, false);

      manager.incrementCountSync();
      expect(manager.isLimitReached, false);

      manager.incrementCountSync();
      expect(manager.isLimitReached, true);
    });
  });
}
