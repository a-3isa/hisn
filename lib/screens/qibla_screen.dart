import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:adhan/adhan.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../services/location_service.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';
import '../widgets/calibration_overlay.dart';
import '../widgets/compass_custompainter.dart';
import '../widgets/kaaba_widget.dart';

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> with WidgetsBindingObserver {
  final LocationService _locationService = LocationService();

  Future<Position>? _positionFuture;
  bool _wasAligned = false;
  bool _showCalibration = false;

  // Compass smoothing state
  double? _smoothedHeading;

  // ─── Alignment threshold in degrees ───
  static const double _alignmentThreshold = 5.0;

  /// Start a position request whose failure can never escape to the zone.
  ///
  /// `determinePosition` throws for expected conditions (GPS off, permission
  /// denied). The FutureBuilder only attaches after the next build, so a future
  /// that fails before then has no listener and Flutter reports it as a fatal
  /// uncaught error. Registering a no-op handler up front marks it handled; the
  /// FutureBuilder still receives the error and renders the retry UI.
  Future<Position> _requestPosition() {
    final future = _locationService.determinePosition();
    future.then<void>((_) {}, onError: (Object _) {});
    return future;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _positionFuture = _requestPosition();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _showCalibration = true);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // When user returns to the app, refresh location in case they
    // enabled GPS while away.
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {
        _positionFuture = _requestPosition();
      });
    }
  }

  // ─── Compass heading smoother ───
  /// Applies a low-pass filter that correctly handles the 360°/0° boundary.
  double _smoothHeading(double rawHeading) {
    if (_smoothedHeading == null) {
      _smoothedHeading = rawHeading;
      return rawHeading;
    }

    // Compute shortest-arc delta (handles wraparound)
    double delta = rawHeading - _smoothedHeading!;
    if (delta > 180) delta -= 360;
    if (delta < -180) delta += 360;

    // 70 % previous + 30 % new  →  smooth without lag
    _smoothedHeading = (_smoothedHeading! + delta * 0.3) % 360;
    return _smoothedHeading!;
  }

  /// Proper angular difference that handles 360°/0° wraparound.
  static double _angularDifference(double a, double b) {
    double diff = ((a - b) % 360 + 360) % 360;
    return diff > 180 ? 360 - diff : diff;
  }

  // ================================================================
  // BUILD
  // ================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(),
      body: Stack(
        children: [
          _buildBackground(
            child: SafeArea(
              child: FutureBuilder<Position>(
                future: _positionFuture,
                builder: (context, snapshot) {
                  if (snapshot.hasError) return _buildErrorState();
                  if (!snapshot.hasData) return _buildLoadingState();
                  return _buildCompassView(snapshot.data!);
                },
              ),
            ),
          ),
          if (_showCalibration)
            CalibrationOverlay(
              onDismiss: () {
                HapticFeedback.mediumImpact();
                setState(() => _showCalibration = false);
              },
            ),
        ],
      ),
    );
  }

  // ─── AppBar ───

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white),
        onPressed: () => Navigator.of(context).pop(),
      ),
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
    );
  }

  // ─── Background gradient ───

  Widget _buildBackground({required Widget child}) {
    return Container(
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
      child: child,
    );
  }

  // ─── Error State ───

  Widget _buildErrorState() {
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
            color: AppConstants.backgroundDark.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppConstants.error.withValues(alpha: 0.3),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: AppConstants.error.withValues(alpha: 0.1),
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
                  color: AppConstants.error.withValues(alpha: 0.1),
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
                  fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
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
                  fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  setState(() {
                    _smoothedHeading = null;
                    _positionFuture = _requestPosition();
                  });
                },
                icon: const Icon(Icons.refresh_rounded),
                label: Text(
                  LocaleHelper.isArabic ? 'إعادة المحاولة' : 'Retry',
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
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
                  shadowColor: AppConstants.secondaryGold.withValues(
                    alpha: 0.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Loading State ───

  Widget _buildLoadingState() {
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
                        color: AppConstants.secondaryGold.withValues(
                          alpha: 1 - value,
                        ),
                        width: 2,
                      ),
                    ),
                  );
                },
                onEnd: () {
                  if (mounted) setState(() {});
                },
              ),
              // Spinner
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
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            ),
          ),
        ],
      ),
    );
  }

  // ─── Main Compass View ───

  Widget _buildCompassView(Position position) {
    final coordinates = Coordinates(position.latitude, position.longitude);
    final qiblaDirection = Qibla(coordinates).direction;

    return StreamBuilder<CompassEvent>(
      stream: FlutterCompass.events,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildCompassError(snapshot.error.toString());
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppConstants.secondaryGold),
          );
        }

        double? rawDirection = snapshot.data?.heading;
        if (rawDirection == null) {
          return _buildNoSensorState();
        }

        // Smooth the compass heading
        final direction = _smoothHeading(rawDirection);

        // ── Alignment detection with wraparound fix ──
        final angleDiff = _angularDifference(direction, qiblaDirection);
        final isAligned = angleDiff < _alignmentThreshold;

        // Debounced haptic feedback
        if (isAligned != _wasAligned) {
          if (isAligned) {
            HapticFeedback.mediumImpact();
            Future.delayed(const Duration(milliseconds: 100), () {
              if (mounted && isAligned) HapticFeedback.lightImpact();
            });
          }
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _wasAligned = isAligned);
          });
        }

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              const SizedBox(height: 40),
              _buildStatusIndicator(isAligned),
              const SizedBox(height: 40),
              _buildCompassDial(direction, qiblaDirection, isAligned),
              const SizedBox(height: 50),
              _buildFooter(isAligned, direction, qiblaDirection),
              const SizedBox(height: 30),
            ],
          ),
        );
      },
    );
  }

  // ─── Compass error state ───

  Widget _buildCompassError(String error) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(32),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppConstants.backgroundDark.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppConstants.error.withValues(alpha: 0.3)),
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
              'Error reading compass: $error',
              style: const TextStyle(color: Colors.white),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ─── No compass sensor state ───

  Widget _buildNoSensorState() {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(32),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppConstants.backgroundDark.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sensors_off, color: Colors.orange, size: 48),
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

  // ─── Status indicator pill ───

  Widget _buildStatusIndicator(bool isAligned) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: isAligned
            ? AppConstants.primaryGreen.withValues(alpha: 0.2)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isAligned ? AppConstants.primaryGreen : Colors.white24,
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
              color: isAligned ? AppConstants.primaryGreen : Colors.white38,
              boxShadow: isAligned
                  ? [
                      BoxShadow(
                        color: AppConstants.primaryGreen.withValues(alpha: 0.6),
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
              color: isAligned ? AppConstants.primaryGreen : Colors.white70,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            ),
            child: Text(
              isAligned
                  ? (LocaleHelper.isArabic ? 'متجه نحو القبلة' : 'Facing Qibla')
                  : (LocaleHelper.isArabic
                        ? 'اضبط الاتجاه'
                        : 'Adjust Direction'),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Compass dial with Kaaba ───

  Widget _buildCompassDial(
    double direction,
    double qiblaDirection,
    bool isAligned,
  ) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: direction),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      builder: (context, animatedDirection, child) {
        return Container(
          height: 340,
          width: 340,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: isAligned
                ? [
                    BoxShadow(
                      color: AppConstants.primaryGreen.withValues(alpha: 0.3),
                      blurRadius: 40,
                      spreadRadius: 10,
                    ),
                    BoxShadow(
                      color: AppConstants.secondaryGold.withValues(alpha: 0.2),
                      blurRadius: 60,
                      spreadRadius: 20,
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Alignment pulse
              if (isAligned)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 1500),
                  curve: Curves.easeInOut,
                  builder: (context, value, child) {
                    return Container(
                      width: 300 + (value * 40),
                      height: 300 + (value * 40),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppConstants.primaryGreen.withValues(
                            alpha: 0.5 - (value * 0.5),
                          ),
                          width: 2,
                        ),
                      ),
                    );
                  },
                  onEnd: () {
                    if (mounted && isAligned) setState(() {});
                  },
                ),

              // The compass dial
              CustomPaint(
                size: const Size(300, 300),
                painter: CompassCustomPainter(angle: animatedDirection),
              ),

              // Kaaba icon pointing to Qibla
              Transform.rotate(
                angle: (qiblaDirection - animatedDirection) * (pi / 180),
                child: Container(
                  alignment: Alignment.topCenter,
                  height: 300,
                  child: const KaabaWidget(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ─── Footer info panel ───

  Widget _buildFooter(bool isAligned, double direction, double qiblaDirection) {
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
          _buildInfoRow(
            icon: Icons.explore,
            label: LocaleHelper.isArabic ? 'اتجاه القبلة' : 'Qibla Direction',
            value: '${qiblaDirection.toStringAsFixed(1)}°',
            color: AppConstants.secondaryGold,
          ),
          const SizedBox(height: 16),
          Divider(color: Colors.white.withValues(alpha: 0.1), height: 1),
          const SizedBox(height: 16),
          _buildInfoRow(
            icon: Icons.navigation,
            label: LocaleHelper.isArabic ? 'الاتجاه الحالي' : 'Current Heading',
            value: '${direction.toStringAsFixed(1)}°',
            color: Colors.white70,
          ),
          const SizedBox(height: 16),
          Divider(color: Colors.white.withValues(alpha: 0.1), height: 1),
          const SizedBox(height: 16),
          _buildInfoRow(
            icon: Icons.compare_arrows,
            label: LocaleHelper.isArabic ? 'الفرق' : 'Difference',
            value:
                '${_angularDifference(direction, qiblaDirection).toStringAsFixed(1)}°',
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
