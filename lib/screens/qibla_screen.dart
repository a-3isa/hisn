import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:adhan/adhan.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../utils/constants.dart';
import '../utils/locale_helper.dart';
import '../widgets/compass_custompainter.dart';

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  Future<Position>? getPosition;
  bool _wasAligned = false;
  bool _showCalibration = false;

  @override
  void initState() {
    super.initState();
    getPosition = _determinePosition();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          _showCalibration = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          LocaleHelper.isArabic ? 'القبلة' : 'Qibla',
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            fontWeight: FontWeight.bold,
            fontSize: 22,
            color: Colors.white,
            letterSpacing: LocaleHelper.isArabic ? 0 : 0.5,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        // Add subtle blur effect to AppBar
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppConstants.backgroundDark.withValues(alpha: 0.7),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppConstants.backgroundDark,
                  AppConstants.primaryGreen.withValues(alpha: 0.2),
                  AppConstants.backgroundDark,
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
            child: SafeArea(
              child: FutureBuilder<Position>(
                future: getPosition,
                builder: (context, snapshot) {
                  // Enhanced Error State
                  if (snapshot.hasError) {
                    return Center(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.0, end: 1.0),
                        duration: const Duration(milliseconds: 600),
                        curve: Curves.easeOutBack,
                        builder: (context, value, child) {
                          return Transform.scale(
                            scale: value,
                            child: Opacity(opacity: value, child: child),
                          );
                        },
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 32),
                          padding: const EdgeInsets.all(32),
                          decoration: BoxDecoration(
                            color: AppConstants.backgroundDark.withValues(
                              alpha: 0.8,
                            ),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: AppConstants.error.withValues(alpha: 0.3),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppConstants.error.withValues(
                                  alpha: 0.1,
                                ),
                                blurRadius: 20,
                                spreadRadius: 5,
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: AppConstants.error.withValues(
                                    alpha: 0.1,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.location_off_rounded,
                                  color: AppConstants.error,
                                  size: 56,
                                ),
                              ),
                              const SizedBox(height: 24),
                              Text(
                                LocaleHelper.isArabic
                                    ? 'يرجى تفعيل خدمة الموقع'
                                    : 'Please enable location services',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: LocaleHelper.isArabic
                                      ? 'Amiri'
                                      : 'Inter',
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                LocaleHelper.isArabic
                                    ? 'نحتاج إلى موقعك لتحديد اتجاه القبلة بدقة'
                                    : 'We need your location to accurately determine Qibla direction',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                  fontFamily: LocaleHelper.isArabic
                                      ? 'Amiri'
                                      : 'Inter',
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 24),
                              ElevatedButton.icon(
                                onPressed: () {
                                  HapticFeedback.lightImpact();
                                  setState(() {
                                    getPosition = _determinePosition();
                                  });
                                },
                                icon: const Icon(Icons.refresh_rounded),
                                label: Text(
                                  LocaleHelper.isArabic
                                      ? 'إعادة المحاولة'
                                      : 'Retry',
                                  style: TextStyle(
                                    fontFamily: LocaleHelper.isArabic
                                        ? 'Amiri'
                                        : 'Inter',
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppConstants.secondaryGold,
                                  foregroundColor: AppConstants.backgroundDark,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 32,
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  elevation: 8,
                                  shadowColor: AppConstants.secondaryGold
                                      .withValues(alpha: 0.4),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }

                  // Enhanced Loading State
                  if (!snapshot.hasData) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              // Outer pulsing ring
                              TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0.0, end: 1.0),
                                duration: const Duration(milliseconds: 1500),
                                curve: Curves.easeInOut,
                                builder: (context, value, child) {
                                  return Container(
                                    width: 80 + (value * 20),
                                    height: 80 + (value * 20),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppConstants.secondaryGold
                                            .withValues(alpha: 1 - value),
                                        width: 2,
                                      ),
                                    ),
                                  );
                                },
                                onEnd: () {
                                  if (mounted) setState(() {});
                                },
                              ),
                              // Main spinner
                              const SizedBox(
                                width: 60,
                                height: 60,
                                child: CircularProgressIndicator(
                                  color: AppConstants.secondaryGold,
                                  strokeWidth: 3,
                                ),
                              ),
                              // Center icon
                              const Icon(
                                Icons.explore_outlined,
                                color: AppConstants.secondaryGold,
                                size: 32,
                              ),
                            ],
                          ),
                          const SizedBox(height: 32),
                          Text(
                            LocaleHelper.isArabic
                                ? 'جاري تحديد موقعك...'
                                : 'Finding your location...',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 16,
                              fontFamily: LocaleHelper.isArabic
                                  ? 'Amiri'
                                  : 'Inter',
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  // Main Compass View
                  Position positionResult = snapshot.data!;
                  Coordinates coordinates = Coordinates(
                    positionResult.latitude,
                    positionResult.longitude,
                  );
                  double qiblaDirection = Qibla(coordinates).direction;

                  return StreamBuilder(
                    stream: FlutterCompass.events,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(
                          child: Container(
                            margin: const EdgeInsets.all(32),
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: AppConstants.backgroundDark.withValues(
                                alpha: 0.8,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppConstants.error.withValues(
                                  alpha: 0.3,
                                ),
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  color: AppConstants.error,
                                  size: 48,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Error reading compass: ${snapshot.error}',
                                  style: const TextStyle(color: Colors.white),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: AppConstants.secondaryGold,
                          ),
                        );
                      }

                      double? direction = snapshot.data?.heading;

                      if (direction == null) {
                        return Center(
                          child: Container(
                            margin: const EdgeInsets.all(32),
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: AppConstants.backgroundDark.withValues(
                                alpha: 0.8,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.orange.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.sensors_off,
                                  color: Colors.orange,
                                  size: 48,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  LocaleHelper.isArabic
                                      ? 'الجهاز لا يحتوي على حساسات البوصلة'
                                      : 'Device does not have compass sensors',
                                  style: const TextStyle(color: Colors.white),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      bool isAligned = (direction - qiblaDirection).abs() < 5;

                      // Enhanced Haptic Feedback (Debounced)
                      if (isAligned != _wasAligned) {
                        if (isAligned) {
                          HapticFeedback.mediumImpact();
                          // Optional: Add a second gentle haptic for confirmation
                          Future.delayed(const Duration(milliseconds: 100), () {
                            if (mounted && isAligned) {
                              HapticFeedback.lightImpact();
                            }
                          });
                        }
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) {
                            setState(() {
                              _wasAligned = isAligned;
                            });
                          }
                        });
                      }

                      double targetDirection = direction;

                      return SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          children: [
                            const SizedBox(height: 40),

                            // Status Indicator
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.easeInOut,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: isAligned
                                    ? AppConstants.primaryGreen.withValues(
                                        alpha: 0.2,
                                      )
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isAligned
                                      ? AppConstants.primaryGreen
                                      : Colors.white24,
                                  width: 1.5,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 300),
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isAligned
                                          ? AppConstants.primaryGreen
                                          : Colors.white38,
                                      boxShadow: isAligned
                                          ? [
                                              BoxShadow(
                                                color: AppConstants.primaryGreen
                                                    .withValues(alpha: 0.6),
                                                blurRadius: 8,
                                                spreadRadius: 2,
                                              ),
                                            ]
                                          : [],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 300),
                                    style: TextStyle(
                                      color: isAligned
                                          ? AppConstants.primaryGreen
                                          : Colors.white70,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      fontFamily: LocaleHelper.isArabic
                                          ? 'Amiri'
                                          : 'Inter',
                                    ),
                                    child: Text(
                                      isAligned
                                          ? (LocaleHelper.isArabic
                                                ? 'متجه نحو القبلة'
                                                : 'Facing Qibla')
                                          : (LocaleHelper.isArabic
                                                ? 'اضبط الاتجاه'
                                                : 'Adjust Direction'),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 40),

                            // Compass Container with Enhanced Animations
                            TweenAnimationBuilder<double>(
                              tween: Tween<double>(end: targetDirection),
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut,
                              builder: (context, animatedDirection, child) {
                                return Container(
                                  height: 340,
                                  width: 340,
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    // Outer glow when aligned
                                    boxShadow: isAligned
                                        ? [
                                            BoxShadow(
                                              color: AppConstants.primaryGreen
                                                  .withValues(alpha: 0.3),
                                              blurRadius: 40,
                                              spreadRadius: 10,
                                            ),
                                            BoxShadow(
                                              color: AppConstants.secondaryGold
                                                  .withValues(alpha: 0.2),
                                              blurRadius: 60,
                                              spreadRadius: 20,
                                            ),
                                          ]
                                        : [
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                alpha: 0.3,
                                              ),
                                              blurRadius: 20,
                                              spreadRadius: 5,
                                            ),
                                          ],
                                  ),
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      // Alignment pulse effect
                                      if (isAligned)
                                        TweenAnimationBuilder<double>(
                                          tween: Tween(begin: 0.0, end: 1.0),
                                          duration: const Duration(
                                            milliseconds: 1500,
                                          ),
                                          curve: Curves.easeInOut,
                                          builder: (context, value, child) {
                                            return Container(
                                              width: 300 + (value * 40),
                                              height: 300 + (value * 40),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: AppConstants
                                                      .primaryGreen
                                                      .withValues(
                                                        alpha:
                                                            0.5 - (value * 0.5),
                                                      ),
                                                  width: 2,
                                                ),
                                              ),
                                            );
                                          },
                                          onEnd: () {
                                            if (mounted && isAligned) {
                                              setState(() {});
                                            }
                                          },
                                        ),

                                      // The Rotating Compass Dial
                                      CustomPaint(
                                        size: const Size(300, 300),
                                        painter: CompassCustomPainter(
                                          angle: animatedDirection,
                                        ),
                                      ),

                                      // The Kaaba Icon (Points to Qibla)
                                      Transform.rotate(
                                        angle:
                                            (qiblaDirection -
                                                animatedDirection) *
                                            (pi / 180),
                                        child: Container(
                                          alignment: Alignment.topCenter,
                                          height: 300,
                                          child:
                                              // AnimatedScale(
                                              //   scale: isAligned ? 1.1 : 1.0,
                                              //   duration: const Duration(
                                              //     milliseconds: 100,
                                              //   ),
                                              //   curve: Curves.easeOutBack,
                                              //   child:
                                              _buildKaabaWidget(),
                                          // ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),

                            const SizedBox(height: 50),

                            // Enhanced Footer Info
                            _buildEnhancedFooter(
                              isAligned,
                              direction,
                              qiblaDirection,
                            ),

                            const SizedBox(height: 30),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),

          // Calibration Overlay
          if (_showCalibration)
            _CalibrationOverlay(
              onDismiss: () {
                HapticFeedback.mediumImpact();
                setState(() {
                  _showCalibration = false;
                });
              },
            ),
        ],
      ),
    );
  }

  // Enhanced Footer Widget
  Widget _buildEnhancedFooter(
    bool isAligned,
    double direction,
    double qiblaDirection,
  ) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppConstants.backgroundDark.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.1),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Qibla Direction
          _buildInfoRow(
            icon: Icons.explore,
            label: LocaleHelper.isArabic ? 'اتجاه القبلة' : 'Qibla Direction',
            value: '${qiblaDirection.toStringAsFixed(1)}°',
            color: AppConstants.secondaryGold,
          ),
          const SizedBox(height: 16),
          Divider(color: Colors.white.withValues(alpha: 0.1), height: 1),
          const SizedBox(height: 16),
          // Current Heading
          _buildInfoRow(
            icon: Icons.navigation,
            label: LocaleHelper.isArabic ? 'الاتجاه الحالي' : 'Current Heading',
            value: '${direction.toStringAsFixed(1)}°',
            color: Colors.white70,
          ),
          const SizedBox(height: 16),
          Divider(color: Colors.white.withValues(alpha: 0.1), height: 1),
          const SizedBox(height: 16),
          // Difference
          _buildInfoRow(
            icon: Icons.compare_arrows,
            label: LocaleHelper.isArabic ? 'الفرق' : 'Difference',
            value: '${(qiblaDirection - direction).abs().toStringAsFixed(1)}°',
            color: isAligned ? AppConstants.primaryGreen : Colors.white70,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.bold,
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
          ),
        ),
      ],
    );
  }
}

class _CalibrationOverlay extends StatefulWidget {
  final VoidCallback onDismiss;

  const _CalibrationOverlay({required this.onDismiss});

  @override
  State<_CalibrationOverlay> createState() => _CalibrationOverlayState();
}

class _CalibrationOverlayState extends State<_CalibrationOverlay>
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
                  parent: ModalRoute.of(context)?.animation ?? const AlwaysStoppedAnimation(1.0),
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
                      // Animation placeholder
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

class _PhoneMotionPainter extends CustomPainter {
  final double progress;

  _PhoneMotionPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Draw the Figure-8 Path (Infinity symbol)
    final path = Path();
    final width = size.width;
    final height = size.height;

    // Proper infinity symbol math
    // x = a * cos(t) / (1 + sin(t)^2)
    // y = a * sin(t) * cos(t) / (1 + sin(t)^2)

    final cx = width / 2;
    final cy = height / 2;
    final scale = width * 0.4;

    // Draw the track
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

    // Draw faint track
    final trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, trackPaint);

    // 2. Draw moving phone
    // Calculate position based on progress
    double t = progress * 2 * pi;
    double sinT = sin(t);
    double cosT = cos(t);
    double factor = 1 + sinT * sinT;

    double x = cx + (scale * cosT) / factor;
    double y = cy + (scale * sinT * cosT) / factor;

    // Draw trail
    // (Implementation of trail omitted for brevity/performance, ensuring smooth single point movement first)

    // Draw Phone Icon
    canvas.save();
    canvas.translate(x, y);

    // Rotate phone slightly as it moves
    double angle = sin(t) * 0.5; // Tilt back and forth
    canvas.rotate(angle);

    // Phone Body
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

// Draw a clean Vector Kaaba instead of using a potentially buggy image asset
Widget _buildKaabaWidget() {
  return TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.0, end: 1.0),
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOutCubic,
    builder: (context, value, child) {
      return Opacity(
        opacity: value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 8),
          child: Transform.scale(
            scale: value,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ================= Kaaba Body =================
                Container(
                  width: 40,
                  height: 50,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.black,
                        Colors.grey.shade900,
                        Colors.black,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.6),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                      BoxShadow(
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                        blurRadius: 20,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      // ===== Fabric texture overlay =====
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.white.withValues(alpha: 0.04),
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.15),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // ===== Gold embroidered band =====
                      Positioned(
                        top: 10,
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFFB8860B),
                                Color(0xFFFFE27A),
                                Color(0xFFB8860B),
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFFD4AF37,
                                ).withValues(alpha: 0.35),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                      ),

                      // ===== Calligraphy dividers =====
                      Positioned(
                        top: 10,
                        left: 4,
                        right: 4,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: List.generate(
                            6,
                            (_) => Container(
                              width: 1,
                              height: 6,
                              color: Colors.black.withValues(alpha: 0.35),
                            ),
                          ),
                        ),
                      ),

                      // ===== Kaaba Door =====
                      Positioned(
                        bottom: 10,
                        left: 15,
                        child: Container(
                          width: 10,
                          height: 18,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFFFFD700), Color(0xFFB8860B)],
                            ),
                            border: Border.all(
                              color: const Color(0xFFFFE27A),
                              width: 0.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFFD4AF37,
                                ).withValues(alpha: 0.45),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                          child: Center(
                            child: Container(
                              width: 3.2,
                              height: 3.2,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.black.withValues(alpha: 0.4),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // ===== Corner light highlight =====
                      Positioned(
                        top: 0,
                        left: 0,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(5),
                            ),
                            gradient: LinearGradient(
                              colors: [
                                Colors.white.withValues(alpha: 0.12),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 4),

                // ================= Pointer =================
                Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    // Transform.translate(
                    //   offset: const Offset(0, 2),
                    //   child: ClipPath(
                    //     clipper: TriangleClipper(),
                    //     child: Container(
                    //       width: 14,
                    //       height: 9,
                    //       color: Colors.black.withValues(alpha: 0.35),
                    //     ),
                    //   ),
                    // ),
                    ClipPath(
                      clipper: TriangleClipper(),
                      child: Container(
                        width: 15,
                        height: 10,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFFFD700), Color(0xFFB8860B)],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class TriangleClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(size.width / 2, size.height);
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(TriangleClipper oldClipper) => false;
}

Future<Position> _determinePosition() async {
  bool serviceEnabled;
  LocationPermission permission;

  serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    return Future.error('Location services are disabled.');
  }

  permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) {
      return Future.error('Location permissions are denied');
    }
  }

  if (permission == LocationPermission.deniedForever) {
    return Future.error(
      'Location permissions are permanently denied, we cannot request permissions.',
    );
  }

  return await Geolocator.getCurrentPosition();
}
