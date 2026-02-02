import 'dart:math';
import 'package:flutter/material.dart';

class CompassCustomPainter extends CustomPainter {
  final double angle;

  const CompassCustomPainter({required this.angle});

  // Calculate rotation angle in radians (Clockwise from North)
  double get rotation => -angle * pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Setup Center
    canvas.translate(size.width / 2, size.height / 2);

    // 2. Rotate the entire dial based on heading
    canvas.rotate(rotation);

    // --- ENHANCED PAINTS ---

    // 1. OUTER SHADOW (Deeper, more realistic)
    Paint outerShadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15);

    // 2. BEZEL (Enhanced 3D Gold Rim with better gradients)
    Paint bezelPaint = Paint()
      ..shader = const SweepGradient(
        colors: [
          Color(0xFFB8860B), // Bronze
          Color(0xFFD4AF37), // Dark Gold
          Color(0xFFFFD700), // Bright Gold
          Color(0xFFF7EF8A), // Light Gold highlight
          Color(0xFFFFD700), // Bright Gold
          Color(0xFFD4AF37), // Dark Gold
          Color(0xFFB8860B), // Bronze
          Color(0xFF8B7355), // Deep bronze shadow
          Color(0xFFB8860B), // Back to bronze
        ],
        stops: [0.0, 0.15, 0.3, 0.5, 0.7, 0.85, 0.92, 0.96, 1.0],
        transform: GradientRotation(pi / 4), // Rotate for lighting effect
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: 130))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14;

    // 3. INNER BEZEL HIGHLIGHT (Adds depth)
    Paint innerBezelHighlight = Paint()
      ..shader = SweepGradient(
        colors: [
          Colors.white.withValues(alpha: 0.3),
          Colors.transparent,
          Colors.white.withValues(alpha: 0.3),
          Colors.transparent,
        ],
        stops: const [0.0, 0.25, 0.5, 0.75],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: 125))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    // 4. FACE (Enhanced cream with subtle texture)
    Paint facePaint = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0xFFFFFEF5), // Warm white center
          Color(0xFFFFFDD0), // Cream
          Color(0xFFF5EEC8), // Slightly darker
          Color(0xFFE8E0C0), // Darker cream edges
        ],
        stops: [0.0, 0.3, 0.7, 1.0],
        radius: 0.95,
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: 124))
      ..style = PaintingStyle.fill;

    // 5. INNER SHADOW (Concave effect on face)
    Paint innerShadowPaint = Paint()
      ..shader = RadialGradient(
        colors: [Colors.transparent, Colors.black.withValues(alpha: 0.08)],
        stops: const [0.85, 1.0],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: 118))
      ..style = PaintingStyle.fill;

    // --- DRAWING LAYERS (Order matters for depth) ---

    // 1. Outer shadow (furthest back)
    canvas.drawCircle(const Offset(0, 3), 132, outerShadowPaint);

    // 2. Bezel outer edge (dark ring for depth)
    canvas.drawCircle(
      Offset.zero,
      131,
      Paint()
        ..color = const Color(0xFF6B5B3D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // 3. Main bezel
    canvas.drawCircle(Offset.zero, 124, bezelPaint);

    // 4. Inner bezel highlight
    canvas.drawCircle(Offset.zero, 124, innerBezelHighlight);

    // 5. Face background
    canvas.drawCircle(Offset.zero, 118, facePaint);

    // 6. Inner shadow on face
    canvas.drawCircle(Offset.zero, 118, innerShadowPaint);

    // 7. Inner bevel (separates bezel and face)
    canvas.drawCircle(
      Offset.zero,
      118,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.15)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // 8. Subtle inner highlight
    // canvas.drawCircle(
    //   Offset.zero,
    //   116.5,
    //   Paint()
    //     ..color = Colors.white.withValues(alpha: 0.3)
    //     ..style = PaintingStyle.stroke
    //     ..strokeWidth = 0.8,
    // );

    // 9. DEGREE RING (Subtle background for reference)
    _drawDegreeRing(canvas);

    // 10. COMPASS ROSE (Enhanced 3D star)
    _drawEnhancedCompassRose(canvas, 80);

    // 11. TICKS & LABELS
    _drawEnhancedTicksAndLabels(canvas);

    // 12. CENTER PIN (Enhanced with better 3D effect)
    _drawCenterPin(canvas);
  }

  // Draws subtle degree markers in background
  void _drawDegreeRing(Canvas canvas) {
    for (int i = 0; i < 360; i += 5) {
      if (i % 10 != 0) {
        // Only minor degrees
        double rad = (i - 90) * pi / 180;
        canvas.drawCircle(
          Offset(105 * cos(rad), 105 * sin(rad)),
          0.8,
          Paint()..color = Colors.black.withValues(alpha: 0.1),
        );
      }
    }
  }

  // Enhanced 8-point star with better shading and depth
  void _drawEnhancedCompassRose(Canvas canvas, double radius) {
    // Enhanced paint with gradients for 3D effect
    Paint createGradientPaint(bool isLight) {
      return Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isLight
              ? [
                  const Color(0xFFFFD700), // Bright gold
                  const Color(0xFFD4AF37), // Medium gold
                  const Color(0xFFC9A12C), // Darker gold
                ]
              : [
                  const Color(0xFFB8860B), // Dark gold
                  const Color(0xFF8B6914), // Deeper bronze
                  const Color(0xFF6B5010), // Very dark bronze
                ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius));
    }

    // Drop shadow for rose
    Paint roseShadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    // Main Points (N, E, S, W) - Enhanced
    double mainLen = radius * 0.96;
    double width = radius * 0.22;

    for (int i = 0; i < 4; i++) {
      canvas.save();
      canvas.rotate(i * pi / 2);

      // Shadow
      Path shadowPath = Path()
        ..moveTo(0, 1)
        ..lineTo(width + 1, 1)
        ..lineTo(0, -mainLen + 1)
        ..close();
      canvas.drawPath(shadowPath, roseShadow);

      // Dark side
      Path path1 = Path()
        ..moveTo(0, 0)
        ..lineTo(width, 0)
        ..lineTo(0, -mainLen)
        ..close();
      canvas.drawPath(path1, createGradientPaint(false));

      // Light side
      Path path2 = Path()
        ..moveTo(0, 0)
        ..lineTo(-width, 0)
        ..lineTo(0, -mainLen)
        ..close();
      canvas.drawPath(path2, createGradientPaint(true));

      // Highlight edge on light side
      canvas.drawLine(
        Offset.zero,
        Offset(0, -mainLen),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.4)
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );

      canvas.restore();
    }

    // Secondary Points (NE, SE, SW, NW) - Enhanced
    double subLen = radius * 0.72;
    width = radius * 0.16;

    for (int i = 0; i < 4; i++) {
      canvas.save();
      canvas.rotate(i * pi / 2 + pi / 4);

      // Shadow
      Path shadowPath = Path()
        ..moveTo(0, 1)
        ..lineTo(width + 1, 1)
        ..lineTo(0, -subLen + 1)
        ..close();
      canvas.drawPath(shadowPath, roseShadow);

      // Dark side
      Path path1 = Path()
        ..moveTo(0, 0)
        ..lineTo(width, 0)
        ..lineTo(0, -subLen)
        ..close();
      canvas.drawPath(path1, createGradientPaint(false));

      // Light side
      Path path2 = Path()
        ..moveTo(0, 0)
        ..lineTo(-width, 0)
        ..lineTo(0, -subLen)
        ..close();
      canvas.drawPath(path2, createGradientPaint(true));

      // Highlight
      canvas.drawLine(
        Offset.zero,
        Offset(0, -subLen),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.3)
          ..strokeWidth = 1
          ..strokeCap = StrokeCap.round,
      );

      canvas.restore();
    }
  }

  void _drawEnhancedTicksAndLabels(Canvas canvas) {
    final List<String> labels = ['N', 'E', 'S', 'W'];

    for (int i = 0; i < 360; i += 2) {
      double rad = (i - 90) * pi / 180;

      bool isCardinal = (i % 90 == 0);
      bool isSubCardinal = (i % 45 == 0 && !isCardinal);
      bool isMajor = (i % 10 == 0);

      double innerRadius = 100;
      double outerRadius = isCardinal
          ? 116
          : (isSubCardinal ? 114 : (isMajor ? 112 : 110));

      double strokeW = isCardinal
          ? 3
          : (isSubCardinal ? 2.5 : (isMajor ? 1.5 : 1));

      Color tickColor = isCardinal
          ? Colors.black87
          : (isMajor ? Colors.black54 : Colors.black26);

      // Draw tick with slight shadow for depth
      // if (isCardinal || isSubCardinal) {
      //   canvas.drawLine(
      //     Offset(
      //       (innerRadius - 0.5) * cos(rad),
      //       (innerRadius - 0.5) * sin(rad),
      //     ),
      //     Offset(
      //       (outerRadius - 0.5) * cos(rad),
      //       (outerRadius - 0.5) * sin(rad),
      //     ),
      //     Paint()
      //       ..color = Colors.black.withValues(alpha: 0.2)
      //       ..strokeWidth = strokeW
      //       ..strokeCap = StrokeCap.round,
      //   );
      // }

      // Main tick
      canvas.drawLine(
        Offset(innerRadius * cos(rad), innerRadius * sin(rad)),
        Offset(outerRadius * cos(rad), outerRadius * sin(rad)),
        Paint()
          ..color = tickColor
          ..strokeWidth = strokeW
          ..strokeCap = StrokeCap.round,
      );

      // Cardinal Labels with enhanced styling
      if (isCardinal) {
        int index = i ~/ 90;
        String text = labels[index];

        // Enhanced text with shadow
        TextStyle style = TextStyle(
          color: index == 0 ? const Color(0xFFB71C1C) : Colors.black87,
          fontSize: 15,
          fontWeight: FontWeight.w900,
          fontFamily: 'Times New Roman',
          // shadows: [
          //   Shadow(
          //     color: Colors.black.withValues(alpha: 0.3),
          //     offset: const Offset(0.5, 0.5),
          //     blurRadius: 2,
          //   ),
          // ],
        );

        TextSpan span = TextSpan(text: text, style: style);
        TextPainter tp = TextPainter(
          text: span,
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        );
        tp.layout();

        double textRadius = 83;

        canvas.save();
        canvas.translate(textRadius * cos(rad), textRadius * sin(rad));
        canvas.rotate(rad + pi / 2);
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
        canvas.restore();

        // Enhanced North marker (diamond shape)
        if (index == 0) {
          double markerRadius = 113;
          Offset markerPos = Offset(
            markerRadius * cos(rad),
            markerRadius * sin(rad),
          );

          // Shadow
          canvas.drawCircle(
            markerPos + const Offset(0.5, 0.5),
            4.5,
            Paint()..color = Colors.black.withValues(alpha: 0.3),
          );

          // Main marker
          canvas.drawCircle(
            markerPos,
            4.5,
            Paint()
              ..shader = const RadialGradient(
                colors: [Color(0xFFD32F2F), Color(0xFFB71C1C)],
              ).createShader(Rect.fromCircle(center: markerPos, radius: 4.5)),
          );

          // Highlight
          canvas.drawCircle(
            markerPos - const Offset(1, 1),
            1.5,
            Paint()..color = Colors.white.withValues(alpha: 0.5),
          );
        }
      }
    }
  }

  void _drawCenterPin(Canvas canvas) {
    // Shadow
    // canvas.drawCircle(
    //   const Offset(0.5, 0.5),
    //   9,
    //   Paint()..color = Colors.black.withValues(alpha: 0.4),
    // );

    // Outer ring (metal rim)
    canvas.drawCircle(
      Offset.zero,
      9,
      Paint()
        ..shader = const SweepGradient(
          colors: [
            Color(0xFF9E9E9E),
            Color(0xFFE0E0E0),
            Color(0xFF9E9E9E),
            Color(0xFF616161),
            Color(0xFF9E9E9E),
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 9)),
    );

    // Main pin body
    canvas.drawCircle(
      Offset.zero,
      8,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.9),
            const Color(0xFFE0E0E0),
            const Color(0xFFBDBDBD),
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 8)),
    );

    // Highlight
    canvas.drawCircle(
      const Offset(-2, -2),
      3,
      Paint()..color = Colors.white.withValues(alpha: 0.6),
    );

    // Border
    canvas.drawCircle(
      Offset.zero,
      8,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.black26
        ..strokeWidth = 0.8,
    );

    // Center dot
    canvas.drawCircle(
      Offset.zero,
      1.5,
      Paint()..color = const Color(0xFFB71C1C),
    );
  }

  @override
  bool shouldRepaint(CompassCustomPainter oldDelegate) =>
      oldDelegate.angle != angle;
}
