import 'package:flutter_test/flutter_test.dart';
import 'package:adhan/adhan.dart';

void main() {
  test('Verify Prayer Times Calculation (Mecca)', () {
    // Coordinates for Mecca
    final myCoordinates = Coordinates(21.4225, 39.8262);

    // Date: Today
    final params = CalculationMethod.muslim_world_league.getParameters();
    params.madhab = Madhab.shafi;

    final prayerTimes = PrayerTimes.today(myCoordinates, params);

    print('Fajr: ${prayerTimes.fajr}');
    print('Dhuhr: ${prayerTimes.dhuhr}');
    print('Asr: ${prayerTimes.asr}');
    print('Maghrib: ${prayerTimes.maghrib}');
    print('Isha: ${prayerTimes.isha}');

    expect(prayerTimes.fajr, isNotNull);
    expect(prayerTimes.maghrib, isNotNull);

    // Basic logic check: Fajr < Dhuhr < Asr < Maghrib
    expect(prayerTimes.fajr.isBefore(prayerTimes.dhuhr), true);
    expect(prayerTimes.dhuhr.isBefore(prayerTimes.asr), true);
    expect(prayerTimes.asr.isBefore(prayerTimes.maghrib), true);
  });
}
