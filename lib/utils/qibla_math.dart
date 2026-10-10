import 'package:geomag/geomag.dart';

/// Angle helpers for the Qibla compass. All angles are degrees, clockwise.
class QiblaMath {
  const QiblaMath._();

  /// Wraps [degrees] into [0, 360).
  static double normalize(double degrees) => ((degrees % 360) + 360) % 360;

  /// Signed shortest rotation from [from] to [to], in (-180, 180].
  /// Positive means clockwise (turn right).
  static double shortestDelta(double from, double to) {
    final delta = normalize(to - from);
    return delta > 180 ? delta - 360 : delta;
  }

  /// Unsigned shortest angle between two bearings, in [0, 180].
  static double angularDifference(double a, double b) =>
      shortestDelta(a, b).abs();

  /// Magnetic declination at a location, in degrees east of true north.
  ///
  /// Uses the bundled World Magnetic Model, so it works offline. Returns 0 if
  /// the model cannot produce a value; the compass then reads magnetic north,
  /// which is the previous behaviour.
  static double magneticDeclination(
    double latitude,
    double longitude, {
    double altitudeMeters = 0,
    DateTime? date,
  }) {
    try {
      final result = GeoMag().calculate(
        latitude,
        longitude,
        altitudeMeters * 3.28084,
        date ?? DateTime.now(),
      );
      return result.dec.isFinite ? result.dec : 0;
    } catch (_) {
      return 0;
    }
  }

  /// Converts a magnetic compass heading to a true-north heading.
  ///
  /// The Qibla bearing is measured from true north, so the compass heading must
  /// be too: true = magnetic + declination (declination is positive eastward).
  static double toTrueHeading(double magneticHeading, double declination) =>
      normalize(magneticHeading + declination);
}
