import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/utils/qibla_math.dart';
import 'package:hisn/widgets/compass_custompainter.dart';

/// Screen-space angle (degrees clockwise from the top of the phone) of a point
/// that sits at [bearing] on the compass card when the card shows [heading].
double _screenAngle(double bearing, double heading) {
  // Mirrors the painter (card rotated by -heading) and the Kaaba widget
  // (rotated by qibla - heading, drawn at the top of the dial).
  return QiblaMath.normalize(bearing - heading);
}

void main() {
  test('painter rotates the card counter-clockwise by the heading', () {
    expect(CompassCustomPainter(angle: 0).rotation, 0);
    expect(CompassCustomPainter(angle: 90).rotation, closeTo(-pi / 2, 1e-12));
    expect(CompassCustomPainter(angle: 270).rotation, closeTo(-3 * pi / 2, 1e-12));
  });

  test('facing east puts north on the left of the phone', () {
    // N is at card bearing 0; with heading 90 it must appear at 270 (left).
    expect(_screenAngle(0, 90), 270);
    // E (card bearing 90) is straight ahead.
    expect(_screenAngle(90, 90), 0);
  });

  test('Kaaba is straight ahead exactly when heading equals the bearing', () {
    const qibla = 136.1; // Cairo
    expect(_screenAngle(qibla, qibla), 0);
    // Turning 20 degrees left of Qibla puts the Kaaba 20 degrees to the right.
    expect(_screenAngle(qibla, qibla - 20), closeTo(20, 1e-9));
    // Turning 20 degrees right of Qibla puts it 20 degrees to the left (340).
    expect(_screenAngle(qibla, qibla + 20), closeTo(340, 1e-9));
  });

  test('dial and Kaaba stay locked together across the north wrap', () {
    // The dial animates on an unwrapped angle, the Kaaba rotates by
    // (qibla - dialAngle). Both are periodic, so wrapped and unwrapped agree.
    const qibla = 10.0;
    for (final heading in [358.0, 359.5, 0.5, 2.0]) {
      final unwrapped = heading < 180 ? heading + 360 : heading;
      final fromNormalised = QiblaMath.normalize(qibla - heading);
      final fromUnwrapped = QiblaMath.normalize(qibla - unwrapped);
      expect(fromUnwrapped, closeTo(fromNormalised, 1e-9));
      final dialA = CompassCustomPainter(angle: heading).rotation;
      final dialB = CompassCustomPainter(angle: unwrapped).rotation;
      expect(QiblaMath.normalize(dialA * 180 / pi),
          closeTo(QiblaMath.normalize(dialB * 180 / pi), 1e-9));
    }
  });
}
