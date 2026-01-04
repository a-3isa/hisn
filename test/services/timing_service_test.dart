// test/services/timing_service_test.dart
// Tests for TimingService

import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/services/timing_service.dart';

void main() {
  group('TimingService Tests', () {
    late TimingService service;

    setUp(() {
      service = TimingService();
    });

    test('Should return a valid time category', () {
      final category = service.getCurrentTimeCategory();

      expect(category, isNotEmpty);
      expect([
        'morning_motivation',
        'midday_focus',
        'afternoon_perseverance',
        'evening_gratitude',
        'night_peace',
      ], contains(category));
    });

    test('Should return a time label with content', () {
      final label = service.getTimeLabel();

      expect(label, isNotEmpty);
      // The label will vary based on time of day
      expect(label.length, greaterThan(5));
    });

    test('Should return consistent category for same time', () {
      final category1 = service.getCurrentTimeCategory();
      final category2 = service.getCurrentTimeCategory();

      expect(category1, equals(category2));
    });

    test('Category matches current hour range', () {
      final hour = DateTime.now().hour;
      final category = service.getCurrentTimeCategory();

      if (hour >= 5 && hour < 12) {
        expect(category, 'morning_motivation');
      } else if (hour >= 12 && hour < 14) {
        expect(category, 'midday_focus');
      } else if (hour >= 14 && hour < 17) {
        expect(category, 'afternoon_perseverance');
      } else if (hour >= 17 && hour < 21) {
        expect(category, 'evening_gratitude');
      } else {
        expect(category, 'night_peace');
      }
    });
  });
}
