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
  Coordinates? _coordinates;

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
    FlutterCompass.events?.listen((event) {
      if (mounted && event.heading != null) {
        setState(() => _heading = event.heading);
      }
    });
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
    final heading = _heading ?? 0;
    final needleAngle = qiblaAngle - heading;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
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

          // Compass
          SizedBox(
            width: 280,
            height: 280,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Compass dial
                CustomPaint(
                  size: const Size(280, 280),
                  painter: _CompassPainter(),
                ),

                // Qibla needle
                Transform.rotate(
                  angle: needleAngle * (math.pi / 180),
                  child: const _QiblaNeedle(),
                ),

                // Kaaba icon at top
                Positioned(
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: darkBg,
                      shape: BoxShape.circle,
                      border: Border.all(color: gold, width: 2),
                    ),
                    child: const Icon(Icons.mosque, color: gold, size: 20),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Qibla label
          Text(
            'Qibla: ${qiblaAngle.toStringAsFixed(0)}° ${_getCardinalDirection(qiblaAngle)}',
            style: const TextStyle(color: Colors.white70, fontSize: 16),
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
