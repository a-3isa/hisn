import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/utils/qibla_math.dart';

void main() {
  group('QiblaMath angles', () {
    test('normalize wraps into [0, 360)', () {
      expect(QiblaMath.normalize(0), 0);
      expect(QiblaMath.normalize(360), 0);
      expect(QiblaMath.normalize(-10), 350);
      expect(QiblaMath.normalize(725), 5);
    });

    test('shortestDelta takes the short way across north', () {
      expect(QiblaMath.shortestDelta(359, 1), 2);
      expect(QiblaMath.shortestDelta(1, 359), -2);
      expect(QiblaMath.shortestDelta(90, 100), 10);
      expect(QiblaMath.shortestDelta(0, 180), 180);
    });

    test('angularDifference is symmetric and at most 180', () {
      expect(QiblaMath.angularDifference(350, 10), 20);
      expect(QiblaMath.angularDifference(10, 350), 20);
      expect(QiblaMath.angularDifference(0, 180), 180);
      expect(QiblaMath.angularDifference(45, 45), 0);
    });

    test('unwrapped smoothing never jumps across north', () {
      // Mirror of the screen: accumulate shortest-arc steps, never the raw
      // 359 -> 1 jump, so the animated dial turns by 2 degrees, not 358.
      var dial = 359.0;
      var smoothed = 359.0;
      for (final target in [0.0, 1.0, 2.0, 3.0]) {
        final step = QiblaMath.shortestDelta(smoothed, target);
        smoothed = QiblaMath.normalize(smoothed + step);
        dial += step;
        expect(step.abs(), lessThan(5));
      }
      expect(QiblaMath.normalize(dial), closeTo(3, 1e-9));
      expect(dial, closeTo(363, 1e-9));
    });
  });

  group('QiblaMath true heading', () {
    test('adds eastward declination to the magnetic heading', () {
      expect(QiblaMath.toTrueHeading(90, 5), 95);
      expect(QiblaMath.toTrueHeading(90, -12), 78);
      expect(QiblaMath.toTrueHeading(358, 5), 3);
      expect(QiblaMath.toTrueHeading(2, -5), 357);
    });

    test('declination is plausible at known places (WMM)', () {
      // Cairo is a few degrees east, London near zero, New York ~12 deg west.
      final cairo = QiblaMath.magneticDeclination(30.0444, 31.2357);
      final london = QiblaMath.magneticDeclination(51.5074, -0.1278);
      final newYork = QiblaMath.magneticDeclination(40.7128, -74.0060);
      expect(cairo, inInclusiveRange(3.0, 7.5));
      expect(london, inInclusiveRange(-3.0, 3.0));
      expect(newYork, inInclusiveRange(-15.0, -10.0));
    });

    test('a device facing true Qibla reads aligned only after correction', () {
      // In New York the Qibla is ~58.5 deg true. A phone pointed exactly at it
      // reads ~58.5 - (-12.5) = ~71 deg on a magnetic compass.
      final qibla = Qibla(Coordinates(40.7128, -74.0060)).direction;
      final declination = QiblaMath.magneticDeclination(40.7128, -74.0060);
      final magneticReading = QiblaMath.normalize(qibla - declination);

      final uncorrected = QiblaMath.angularDifference(magneticReading, qibla);
      final corrected = QiblaMath.angularDifference(
        QiblaMath.toTrueHeading(magneticReading, declination),
        qibla,
      );

      expect(uncorrected, greaterThan(10)); // would miss the 5 deg window
      expect(corrected, lessThan(0.001));
    });
  });

  group('Qibla bearings', () {
    // Reference great-circle bearings to the Kaaba, degrees from true north.
    final cases = <String, List<double>>{
      'Cairo': [30.0444, 31.2357, 136.1],
      'London': [51.5074, -0.1278, 118.9],
      'New York': [40.7128, -74.0060, 58.5],
      'Jakarta': [-6.2088, 106.8456, 295.1],
      'Sydney': [-33.8688, 151.2093, 277.5],
    };
    cases.forEach((city, v) {
      test(city, () {
        final bearing = Qibla(Coordinates(v[0], v[1])).direction;
        expect(bearing, closeTo(v[2], 1.0));
      });
    });
  });
}
