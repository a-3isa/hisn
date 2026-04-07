import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../utils/constants.dart';
import '../utils/locale_helper.dart';

/// Full-screen calibration overlay shown when the Qibla compass opens.
///
/// Prompts the user to perform a figure-8 motion to calibrate the
/// magnetometer, then dismisses via [onDismiss].
class CalibrationOverlay extends StatefulWidget {
  final VoidCallback onDismiss;

  const CalibrationOverlay({super.key, required this.onDismiss});

  @override
  State<CalibrationOverlay> createState() => _CalibrationOverlayState();
}

class _CalibrationOverlayState extends State<CalibrationOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            color: Colors.black.withValues(alpha: 0.6),
            child: FadeTransition(
              opacity: Tween<double>(begin: 0.0, end: 1.0).animate(
                CurvedAnimation(
                  parent:
                      ModalRoute.of(context)?.animation ??
                      const AlwaysStoppedAnimation(1.0),
                  curve: Curves.easeOut,
                ),
              ),
              child: Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 32),
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: AppConstants.backgroundDark.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(
                      color: AppConstants.secondaryGold.withValues(alpha: 0.2),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 30,
                        spreadRadius: 10,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Animated Icon
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppConstants.secondaryGold.withValues(
                            alpha: 0.1,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.screen_rotation_rounded,
                          color: AppConstants.secondaryGold,
                          size: 48,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        LocaleHelper.isArabic
                            ? 'معايرة البوصلة'
                            : 'Compass Calibration',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        LocaleHelper.isArabic
                            ? 'لضمان دقة اتجاه القبلة'
                            : 'For accurate Qibla direction',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 16,
                          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),
                      // Figure-8 animation
                      SizedBox(
                        height: 120,
                        width: 200,
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (context, child) {
                            return CustomPaint(
                              painter: _PhoneMotionPainter(
                                progress: _controller.value,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 32),
                      Text(
                        LocaleHelper.isArabic
                            ? 'قم بتحريك هاتفك في شكل رقم 8\nكما هو موضح في الرسم أعلاه'
                            : 'Wave your phone in a figure-8 motion\nas shown in the animation above',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 16,
                          height: 1.5,
                          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: widget.onDismiss,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppConstants.secondaryGold,
                            foregroundColor: AppConstants.backgroundDark,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            LocaleHelper.isArabic ? 'تمت المعايرة' : 'Done',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              fontFamily: LocaleHelper.isArabic
                                  ? 'Amiri'
                                  : 'Inter',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints an animated phone icon moving along a figure-8 (infinity) path.
class _PhoneMotionPainter extends CustomPainter {
  final double progress;

  _PhoneMotionPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    final width = size.width;
    final height = size.height;

    final cx = width / 2;
    final cy = height / 2;
    final scale = width * 0.4;

    // Draw the infinity track
    for (double t = 0; t <= 2 * pi; t += 0.05) {
      double sinT = sin(t);
      double cosT = cos(t);
      double factor = 1 + sinT * sinT;

      double x = cx + (scale * cosT) / factor;
      double y = cy + (scale * sinT * cosT) / factor;

      if (t == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    // Faint track
    final trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, trackPaint);

    // Moving phone position
    double t = progress * 2 * pi;
    double sinT = sin(t);
    double cosT = cos(t);
    double factor = 1 + sinT * sinT;

    double x = cx + (scale * cosT) / factor;
    double y = cy + (scale * sinT * cosT) / factor;

    canvas.save();
    canvas.translate(x, y);

    // Rotate phone slightly as it moves
    double angle = sin(t) * 0.5;
    canvas.rotate(angle);

    // Phone body
    final phonePaint = Paint()
      ..color = AppConstants.secondaryGold
      ..style = PaintingStyle.fill;

    final phoneRect = Rect.fromCenter(
      center: Offset.zero,
      width: 24,
      height: 44,
    );
    final rrect = RRect.fromRectAndRadius(phoneRect, const Radius.circular(4));
    canvas.drawRRect(rrect, phonePaint);

    // Screen
    final screenPaint = Paint()
      ..color = AppConstants.backgroundDark.withValues(alpha: 0.8)
      ..style = PaintingStyle.fill;
    final screenRect = Rect.fromCenter(
      center: Offset.zero,
      width: 20,
      height: 36,
    );
    canvas.drawRect(screenRect, screenPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PhoneMotionPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
