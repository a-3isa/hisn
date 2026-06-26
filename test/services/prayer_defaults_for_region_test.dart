import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/services/prayer_defaults_for_region.dart';

void main() {
  group('PrayerDefaultsForRegion', () {
    test('uses Egyptian method for Cairo coordinates when country is unknown', () {
      final defaults = PrayerDefaultsForRegion.forLocation(
        latitude: 30.0444,
        longitude: 31.2357,
      );

      expect(defaults.calculationMethod, 'egyptian');
    });

    test('infers regional methods from coordinates when country is unknown', () {
      expect(
        PrayerDefaultsForRegion.forLocation(
          latitude: 21.4225,
          longitude: 39.8262,
        ).calculationMethod,
        'umm_al_qura',
      );
      expect(
        PrayerDefaultsForRegion.forLocation(
          latitude: 25.2048,
          longitude: 55.2708,
        ).calculationMethod,
        'dubai',
      );
      expect(
        PrayerDefaultsForRegion.forLocation(
          latitude: 41.0082,
          longitude: 28.9784,
        ).calculationMethod,
        'turkey',
      );
      expect(
        PrayerDefaultsForRegion.forLocation(
          latitude: 24.8607,
          longitude: 67.0011,
        ).calculationMethod,
        'karachi',
      );
      expect(
        PrayerDefaultsForRegion.forLocation(
          latitude: 3.1390,
          longitude: 101.6869,
        ).calculationMethod,
        'singapore',
      );
      expect(
        PrayerDefaultsForRegion.forLocation(
          latitude: 35.6892,
          longitude: 51.3890,
        ).calculationMethod,
        'tehran',
      );
    });

    test('country code remains the primary source when available', () {
      final defaults = PrayerDefaultsForRegion.forLocation(
        latitude: 30.0444,
        longitude: 31.2357,
        countryCode: 'US',
      );

      expect(defaults.calculationMethod, 'north_america');
    });
  });
}
