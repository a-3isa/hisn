import 'dart:async';
import 'dart:math' as math;
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import '../services/location_service.dart';
import '../utils/locale_helper.dart';

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  bool _isLoading = true;
  String? _error;
  double? _qiblaDirection;
  double? _heading;
  double? _smoothedHeading; // Smoothed heading for stable display
  double? _compassAccuracy; // Compass accuracy (0-3 scale)
  bool _isTrueHeading =
      false; // Whether we are using True Heading or Magnetic Heading
  double _declinationOffset = 0.0; // Offset between Magnetic and True North
  Coordinates? _coordinates;

  // OPTIMIZATION: Store subscription to cancel on dispose (fixes memory leak)
  StreamSubscription<CompassEvent>? _compassSubscription;

  // Low-pass filter coefficient (0.0-1.0, lower = smoother but slower)
  static const double _smoothingFactor = 0.15;

  // Theme colors
  static const Color darkBg = Color(0xFF1A1A2E);
  static const Color greenPrimary = Color(0xFF1B5E20);
  static const Color greenLight = Color(0xFF2E7D32);
  static const Color gold = Color(0xFFD4AF37);

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  Future<void> _initLocation() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final position = await LocationService().determinePosition();

    if (position != null) {
      if (!mounted) return;
      _calculateQibla(position);
      _startCompassListener();
    } else {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = LocaleHelper.isArabic
              ? 'يتطلب الوصول إلى الموقع'
              : 'Location access required';
        });
      }
    }
  }

  void _calculateQibla(Position position) {
    final coordinates = Coordinates(position.latitude, position.longitude);
    final qibla = Qibla(coordinates);
    setState(() {
      _coordinates = coordinates;
      _qiblaDirection = qibla.direction;
      _isLoading = false;
    });
  }

  void _startCompassListener() {
    // OPTIMIZATION: Store subscription to cancel on dispose
    _compassSubscription = FlutterCompass.events?.listen((event) {
      if (mounted) {
        // Hybrid Approach:
        // 1. Use Magnetic Heading (event.heading) as the primary driver for responsiveness.
        // 2. Calculate offset from True Heading (event.headingForCameraMode) if available.

        final magneticHeading = event.heading;
        final trueHeading = event.headingForCameraMode;

        if (magneticHeading == null) return;

        // Calculate declination offset if true heading is available
        double offset = _declinationOffset;
        bool isTrue = false;

        if (trueHeading != null) {
          // Calculate the difference between True and Magnetic
          offset = trueHeading - magneticHeading;

          // Normalize offset to -180 to 180
          if (offset > 180) offset -= 360;
          if (offset < -180) offset += 360;

          isTrue = true;
        }
        // Note: If true heading is not available, we use magnetic heading directly.
        // The UI will show a warning about magnetic north.

        // Apply low-pass filter to the magnetic heading for smoothness
        double smoothedMagnetic;
        if (_smoothedHeading == null) {
          smoothedMagnetic = magneticHeading;
        } else {
          smoothedMagnetic = _applyLowPassFilter(
            _smoothedHeading!,
            magneticHeading,
          );
        }

        setState(() {
          _heading = magneticHeading;
          _smoothedHeading = smoothedMagnetic;
          _declinationOffset = offset;
          _compassAccuracy = event.accuracy;
          _isTrueHeading = isTrue;
        });
      }
    });
  }

  /// Apply low-pass filter with proper angle wrap-around handling
  double _applyLowPassFilter(double previous, double current) {
    // Handle angle wrap-around (e.g., 359° to 1°)
    double diff = current - previous;
    if (diff > 180) {
      diff -= 360;
    } else if (diff < -180) {
      diff += 360;
    }

    double smoothed = previous + (_smoothingFactor * diff);

    // Normalize to 0-360
    if (smoothed < 0) smoothed += 360;
    if (smoothed >= 360) smoothed -= 360;

    return smoothed;
  }

  @override
  void dispose() {
    // OPTIMIZATION: Cancel compass subscription to prevent memory leak
    _compassSubscription?.cancel();
    super.dispose();
  }

  String _getCardinalDirection(double angle) {
    const directions = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    return directions[(((angle + 22.5) % 360) / 45).floor()];
  }

  String _getDistance() {
    if (_coordinates == null) return "---";
    final meters = Geolocator.distanceBetween(
      _coordinates!.latitude,
      _coordinates!.longitude,
      21.4225,
      39.8262,
    );
    return "${(meters / 1000).toStringAsFixed(0)} km";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: darkBg,
      body: SafeArea(
        child: Column(
          children: [
            // AppBar
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: greenPrimary,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Expanded(
                    child: Text(
                      'Qibla Finder',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Icon(Icons.settings, color: Colors.white),
                ],
              ),
            ),

            // Content
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: gold))
                  : _error != null
                  ? _buildError()
                  : _buildCompass(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.location_off, size: 64, color: Colors.red),
          const SizedBox(height: 16),
          Text(_error!, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _initLocation,
            style: ElevatedButton.styleFrom(backgroundColor: greenPrimary),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildCompass() {
    final qiblaAngle = _qiblaDirection ?? 0;

    // Get the base magnetic heading (smoothed)
    final magneticHeading = _smoothedHeading ?? _heading ?? 0;

    // Apply the declination offset to get True Heading
    // True Heading = Magnetic Heading + Offset
    var trueHeading = magneticHeading + _declinationOffset;

    // Normalize to 0-360
    if (trueHeading < 0) trueHeading += 360;
    if (trueHeading >= 360) trueHeading -= 360;

    // Use the True Heading (calculated) for the Qibla logic
    final heading = trueHeading;

    // The relative angle from device heading to Qibla direction
    // When this is 0, you're facing Qibla
    final relativeQibla = (qiblaAngle - heading) % 360;

    // Check if user is approximately facing Qibla (within 5 degrees)
    final isFacingQibla =
        relativeQibla.abs() < 5 || (360 - relativeQibla).abs() < 5;

    // Check compass accuracy
    // Android: 0 (unreliable), 1 (low) -> Need calibration. 2 (medium), 3 (high) -> OK.
    // iOS: -1 (invalid) -> Need calibration.
    bool needsCalibration = false;
    if (_compassAccuracy != null) {
      if (Theme.of(context).platform == TargetPlatform.android) {
        needsCalibration = _compassAccuracy! < 2;
      } else {
        // iOS: headingAccuracy is in degrees. -1 is invalid.
        needsCalibration = _compassAccuracy! < 0;
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          // Alignment indicator
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              color: isFacingQibla ? greenLight : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isFacingQibla ? greenLight : Colors.white30,
                width: 2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isFacingQibla ? Icons.check_circle : Icons.explore,
                  color: isFacingQibla ? Colors.white : gold,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Text(
                  isFacingQibla ? 'Facing Qibla' : 'Turn to face Qibla',
                  style: TextStyle(
                    color: isFacingQibla ? Colors.white : Colors.white70,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

          // Calibration warning
          if (needsCalibration) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.warning_amber,
                    color: Colors.orange,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    LocaleHelper.isArabic
                        ? 'حرّك الهاتف بشكل 8 للمعايرة'
                        : 'Move phone in figure-8 to calibrate',
                    style: const TextStyle(color: Colors.orange, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 20),

          // Qibla Direction Text
          Text(
            'Qibla: ${qiblaAngle.toStringAsFixed(0)}° ${_getCardinalDirection(qiblaAngle)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 30),

          // Compass - the dial rotates with device heading so N always points to magnetic north
          SizedBox(
            width: 280,
            height: 280,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Compass dial - rotates counter to heading so N stays at magnetic north
                Transform.rotate(
                  angle: -heading * (math.pi / 180),
                  child: CustomPaint(
                    size: const Size(280, 280),
                    painter: _CompassPainter(),
                  ),
                ),

                // Qibla needle - points to absolute Qibla direction
                // Since the dial compensates for heading, needle uses absolute angle
                Transform.rotate(
                  angle: (qiblaAngle - heading) * (math.pi / 180),
                  child: const _QiblaNeedle(),
                ),

                // Fixed Kaaba indicator at top - when needle points here, you're facing Qibla
                Positioned(
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isFacingQibla ? greenLight : darkBg,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isFacingQibla ? Colors.white : gold,
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      Icons.mosque,
                      color: isFacingQibla ? Colors.white : gold,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Current heading label
          Text(
            'Heading: ${heading.toStringAsFixed(0)}° ${_getCardinalDirection(heading)}',
            style: const TextStyle(color: Colors.white70, fontSize: 16),
          ),

          const SizedBox(height: 8),

          // Heading type indicator (True vs Magnetic)
          if (_isTrueHeading)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_fix_high, color: greenLight, size: 14),
                const SizedBox(width: 4),
                const Text(
                  'Corrected to True North',
                  style: TextStyle(color: greenLight, fontSize: 12),
                ),
              ],
            )
          else
            const Text(
              '(Magnetic North)',
              style: TextStyle(color: Colors.orange, fontSize: 12),
            ),

          const SizedBox(height: 30),

          // Location Card
          _buildInfoCard(
            icon: Icons.location_on,
            iconColor: greenLight,
            title: 'Current Location:',
            value: _coordinates != null
                ? '${_coordinates!.latitude.toStringAsFixed(2)}, ${_coordinates!.longitude.toStringAsFixed(2)}'
                : 'Unknown',
          ),

          const SizedBox(height: 12),

          // Distance Card
          _buildInfoCard(
            icon: Icons.straighten,
            iconColor: gold,
            title: 'Distance:',
            value: _getDistance(),
            trailing: _buildSignalBars(),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF252540),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing,
          const Icon(Icons.chevron_right, color: Colors.white30),
        ],
      ),
    );
  }

  Widget _buildSignalBars() {
    return Row(
      children: List.generate(5, (i) {
        return Container(
          width: 4,
          height: 8 + i * 3.0,
          margin: const EdgeInsets.only(right: 2),
          decoration: BoxDecoration(
            color: i < 4 ? greenLight : Colors.white30,
            borderRadius: BorderRadius.circular(2),
          ),
        );
      }),
    );
  }
}

// Custom Compass Painter
class _CompassPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Outer ring
    final ringPaint = Paint()
      ..color = const Color(0xFF2E7D32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8;
    canvas.drawCircle(center, radius - 4, ringPaint);

    // Inner dial
    final dialPaint = Paint()
      ..shader = RadialGradient(
        colors: [const Color(0xFF1B5E20), const Color(0xFF0D3311)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius - 12, dialPaint);

    // Tick marks and labels
    final tickPaint = Paint()
      ..color = const Color(0xFFD4AF37)
      ..strokeWidth = 2;

    const labels = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];

    for (int i = 0; i < 8; i++) {
      final angle = (i * 45 - 90) * (math.pi / 180);
      final outer = radius - 15;
      final inner = i % 2 == 0 ? radius - 35 : radius - 28;

      final x1 = center.dx + outer * math.cos(angle);
      final y1 = center.dy + outer * math.sin(angle);
      final x2 = center.dx + inner * math.cos(angle);
      final y2 = center.dy + inner * math.sin(angle);

      canvas.drawLine(Offset(x1, y1), Offset(x2, y2), tickPaint);

      // Labels
      final textPainter = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
            color: i == 0 ? Colors.red : const Color(0xFFD4AF37),
            fontSize: i % 2 == 0 ? 16 : 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final labelRadius = radius - 50;
      final lx =
          center.dx + labelRadius * math.cos(angle) - textPainter.width / 2;
      final ly =
          center.dy + labelRadius * math.sin(angle) - textPainter.height / 2;
      textPainter.paint(canvas, Offset(lx, ly));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Qibla Needle Widget
class _QiblaNeedle extends StatelessWidget {
  const _QiblaNeedle();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      height: 200,
      child: CustomPaint(painter: _NeedlePainter()),
    );
  }
}

class _NeedlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Gold needle pointing up
    final needlePath = Path()
      ..moveTo(center.dx, 20) // Tip
      ..lineTo(center.dx - 15, center.dy) // Left
      ..lineTo(center.dx, center.dy + 10) // Bottom center
      ..lineTo(center.dx + 15, center.dy) // Right
      ..close();

    final needlePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFD700), Color(0xFFB8860B)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(needlePath, needlePaint);

    // Center circle
    canvas.drawCircle(center, 8, Paint()..color = const Color(0xFFD4AF37));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
