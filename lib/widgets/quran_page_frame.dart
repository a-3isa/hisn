import 'dart:math';
import 'package:flutter/material.dart';

/// A traditional Islamic manuscript-style frame for Quran pages.
///
/// This widget wraps content with an ornate border featuring:
/// - Green outer border with gold accents
/// - Pink/green floral corner decorations
/// - Inner gold frame line
/// - Cream paper background
class QuranPageFrame extends StatelessWidget {
  final Widget child;
  final double borderWidth;

  const QuranPageFrame({
    super.key,
    required this.child,
    this.borderWidth = 16.0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFFFFDD0), // Cream paper background
      ),
      child: CustomPaint(
        painter: _QuranFramePainter(borderWidth: borderWidth),
        child: Padding(padding: EdgeInsets.all(borderWidth + 8), child: child),
      ),
    );
  }
}

/// Custom painter for the ornate Quran page border.
class _QuranFramePainter extends CustomPainter {
  final double borderWidth;

  // Colors matching traditional Quran manuscript
  static const Color primaryGreen = Color(0xFF228B22); // Forest green
  static const Color darkGreen = Color(0xFF1B5E20);
  static const Color lightGreen = Color(0xFF4CAF50);
  static const Color pinkAccent = Color(0xFFDDA0DD); // Plum pink
  static const Color goldTrim = Color(0xFFB8860B); // Dark goldenrod
  static const Color creamBackground = Color(0xFFFFFDD0);

  _QuranFramePainter({required this.borderWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // Draw outer green border
    _drawOuterBorder(canvas, rect);

    // Draw inner gold line
    _drawInnerGoldLine(canvas, rect);

    // Draw corner decorations
    _drawCornerDecorations(canvas, rect);

    // Draw edge decorations
    _drawEdgeDecorations(canvas, rect);
  }

  void _drawOuterBorder(Canvas canvas, Rect rect) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth
      ..color = primaryGreen;

    // Main green border
    final borderRect = rect.deflate(borderWidth / 2);
    canvas.drawRect(borderRect, paint);

    // Outer gold/brown trim line
    final outerTrimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = goldTrim;
    canvas.drawRect(rect.deflate(1), outerTrimPaint);

    // Inner edge of green border
    final innerTrimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = darkGreen;
    canvas.drawRect(rect.deflate(borderWidth), innerTrimPaint);
  }

  void _drawInnerGoldLine(Canvas canvas, Rect rect) {
    final innerRect = rect.deflate(borderWidth + 4);

    final goldPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = goldTrim;

    canvas.drawRect(innerRect, goldPaint);
  }

  void _drawCornerDecorations(Canvas canvas, Rect rect) {
    final cornerSize = borderWidth * 2.5;

    // Top-left corner
    _drawFloralCorner(canvas, rect.topLeft, cornerSize, 0);

    // Top-right corner
    _drawFloralCorner(canvas, rect.topRight, cornerSize, pi / 2);

    // Bottom-right corner
    _drawFloralCorner(canvas, rect.bottomRight, cornerSize, pi);

    // Bottom-left corner
    _drawFloralCorner(canvas, rect.bottomLeft, cornerSize, 3 * pi / 2);
  }

  void _drawFloralCorner(
    Canvas canvas,
    Offset corner,
    double size,
    double rotation,
  ) {
    canvas.save();
    canvas.translate(corner.dx, corner.dy);
    canvas.rotate(rotation);

    // Background circle for corner
    final bgPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = creamBackground;
    canvas.drawCircle(Offset.zero, size * 0.6, bgPaint);

    // Draw floral pattern - petals
    final petalPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = pinkAccent;

    final leafPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = lightGreen;

    // Draw multiple petals in a circular pattern
    for (var i = 0; i < 8; i++) {
      final angle = (i * pi / 4);
      final petalOffset = Offset(
        cos(angle) * size * 0.35,
        sin(angle) * size * 0.35,
      );

      // Pink petals
      if (i.isEven) {
        canvas.drawCircle(petalOffset, size * 0.15, petalPaint);
      } else {
        // Green leaves
        canvas.drawCircle(petalOffset, size * 0.12, leafPaint);
      }
    }

    // Center dot
    final centerPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = goldTrim;
    canvas.drawCircle(Offset.zero, size * 0.1, centerPaint);

    canvas.restore();
  }

  void _drawEdgeDecorations(Canvas canvas, Rect rect) {
    final decorSize = borderWidth * 0.6;

    // Draw small floral dots along the edges
    final dotPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = pinkAccent;

    final leafDotPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = lightGreen;

    // Top edge decorations
    final topY = borderWidth / 2;
    final spacing = (rect.width - borderWidth * 4) / 10;
    for (var i = 1; i < 10; i++) {
      final x = borderWidth * 2 + spacing * i;
      _drawSmallFloral(
        canvas,
        Offset(x, topY),
        decorSize,
        dotPaint,
        leafDotPaint,
      );
    }

    // Bottom edge decorations
    final bottomY = rect.height - borderWidth / 2;
    for (var i = 1; i < 10; i++) {
      final x = borderWidth * 2 + spacing * i;
      _drawSmallFloral(
        canvas,
        Offset(x, bottomY),
        decorSize,
        dotPaint,
        leafDotPaint,
      );
    }

    // Left edge decorations
    final leftX = borderWidth / 2;
    final vSpacing = (rect.height - borderWidth * 4) / 12;
    for (var i = 1; i < 12; i++) {
      final y = borderWidth * 2 + vSpacing * i;
      _drawSmallFloral(
        canvas,
        Offset(leftX, y),
        decorSize,
        dotPaint,
        leafDotPaint,
      );
    }

    // Right edge decorations
    final rightX = rect.width - borderWidth / 2;
    for (var i = 1; i < 12; i++) {
      final y = borderWidth * 2 + vSpacing * i;
      _drawSmallFloral(
        canvas,
        Offset(rightX, y),
        decorSize,
        dotPaint,
        leafDotPaint,
      );
    }
  }

  void _drawSmallFloral(
    Canvas canvas,
    Offset center,
    double size,
    Paint petalPaint,
    Paint leafPaint,
  ) {
    // Small 4-petal flower
    for (var i = 0; i < 4; i++) {
      final angle = i * pi / 2;
      final offset = Offset(
        center.dx + cos(angle) * size * 0.4,
        center.dy + sin(angle) * size * 0.4,
      );

      if (i.isEven) {
        canvas.drawCircle(offset, size * 0.25, petalPaint);
      } else {
        canvas.drawCircle(offset, size * 0.2, leafPaint);
      }
    }

    // Center
    final centerPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = goldTrim;
    canvas.drawCircle(center, size * 0.15, centerPaint);
  }

  @override
  bool shouldRepaint(_QuranFramePainter oldDelegate) {
    return oldDelegate.borderWidth != borderWidth;
  }
}
