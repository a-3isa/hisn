import 'dart:async';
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
import '../utils/qibla_math.dart';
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

  // ─── Location state ───
  Position? _position;
  LocationServiceException? _locationError;
  bool _loadInFlight = false;

  // ─── Derived from the position ───
  /// Qibla bearing, degrees clockwise from TRUE north.
  double _qiblaDirection = 0;

  /// Magnetic declination, degrees east of true north.
  double _declination = 0;

  // ─── Compass state ───
  StreamSubscription<CompassEvent>? _compassSub;
  String? _compassError;
  bool _noSensor = false;
  bool _lowAccuracy = false;

  /// Smoothed heading in TRUE-north degrees, normalised to [0, 360).
  double? _heading;

  /// The same heading, unwrapped across the 360°/0° boundary. It only drives
  /// the dial animation: tweening a normalised 359° → 1° would spin the dial
  /// back through 180°, whereas the unwrapped value moves by the 2° actually
  /// turned. Rotation is periodic, so the painted result is identical.
  double _dialAngle = 0;

  bool _isAligned = false;
  bool _showCalibration = false;

  // ─── Alignment threshold in degrees ───
  static const double _alignmentThreshold = 5.0;

  /// Once aligned, stay aligned until the error exceeds this, so sensor jitter
  /// on the edge of the window does not flicker the indicator and haptics.
  static const double _alignmentExitThreshold = 8.0;

  /// Low-pass weight of the newest reading (0.3 = 70 % previous + 30 % new).
  static const double _smoothingFactor = 0.3;

  /// iOS reports compass accuracy as plus/minus degrees (negative = invalid).
  /// Android reports none, so this never fires there.
  static const double _poorAccuracyDegrees = 25.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPosition();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _showCalibration = true);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _compassSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // When the user returns (for example from Settings after enabling GPS),
    // refresh the location. With a fix on screen the refresh is silent so the
    // compass does not flash back to the loading state.
    if (state == AppLifecycleState.resumed && mounted) {
      _loadPosition(silent: _position != null);
    }
  }

  // ─── Location ───

  /// Requests a position. Never throws: failures land in [_locationError].
  ///
  /// Only one request runs at a time. The permission dialog backgrounds the
  /// app, and the resume that follows would otherwise start a second request
  /// while the first is still waiting on the dialog.
  Future<void> _loadPosition({bool silent = false}) async {
    if (_loadInFlight) return;
    _loadInFlight = true;
    if (!silent && mounted) {
      setState(() {
        _locationError = null;
        _position = null;
      });
    }

    try {
      final position = await _locationService.determinePosition();
      if (!mounted) return;
      _applyPosition(position);
    } on LocationServiceException catch (e) {
      _handleLocationFailure(e, silent: silent);
    } catch (e) {
      _handleLocationFailure(
        LocationServiceException(LocationError.unknown, '$e'),
        silent: silent,
      );
    } finally {
      _loadInFlight = false;
    }
  }

  void _handleLocationFailure(
    LocationServiceException error, {
    required bool silent,
  }) {
    if (!mounted) return;
    // A silent refresh must not replace a working compass with an error.
    if (silent && _position != null) return;
    setState(() {
      _position = null;
      _locationError = error;
    });
  }

  void _applyPosition(Position position) {
    final qibla = Qibla(Coordinates(position.latitude, position.longitude));
    final declination = QiblaMath.magneticDeclination(
      position.latitude,
      position.longitude,
      altitudeMeters: position.altitude,
    );
    setState(() {
      _position = position;
      _locationError = null;
      _qiblaDirection = qibla.direction;
      _declination = declination;
    });
    _startCompass();
  }

  // ─── Compass ───

  void _startCompass() {
    if (_compassSub != null) return;
    final stream = FlutterCompass.events;
    if (stream == null) {
      setState(() => _noSensor = true);
      return;
    }
    _compassSub = stream.listen(
      _onCompassEvent,
      onError: (Object error) {
        if (mounted) setState(() => _compassError = error.toString());
      },
    );
  }

  void _onCompassEvent(CompassEvent event) {
    if (!mounted) return;
    final magnetic = event.heading;
    if (magnetic == null) {
      if (!_noSensor) setState(() => _noSensor = true);
      return;
    }

    // The Qibla bearing is relative to true north; the sensor reads magnetic.
    final target = QiblaMath.toTrueHeading(magnetic, _declination);

    final previous = _heading;
    final double heading;
    if (previous == null) {
      heading = target;
      _dialAngle = target;
    } else {
      // Low-pass along the shortest arc so 359° → 1° does not average to 180°.
      final step = QiblaMath.shortestDelta(previous, target) * _smoothingFactor;
      heading = QiblaMath.normalize(previous + step);
      _dialAngle += step;
    }

    final difference = QiblaMath.angularDifference(heading, _qiblaDirection);
    final aligned = _isAligned
        ? difference < _alignmentExitThreshold
        : difference < _alignmentThreshold;
    if (aligned && !_isAligned) {
      HapticFeedback.mediumImpact();
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted && _isAligned) HapticFeedback.lightImpact();
      });
    }

    final accuracy = event.accuracy;
    setState(() {
      _noSensor = false;
      _compassError = null;
      _heading = heading;
      _isAligned = aligned;
      _lowAccuracy =
          accuracy != null && (accuracy < 0 || accuracy > _poorAccuracyDegrees);
    });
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
              child: _buildBody(),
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

  Widget _buildBody() {
    final failure = _locationError;
    if (failure != null) return _buildErrorState(failure);
    if (_position == null) return _buildLoadingState();
    return _buildCompassView();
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

  Widget _buildErrorState(LocationServiceException failure) {
    final ar = LocaleHelper.isArabic;

    final IconData icon;
    final String title;
    final String message;
    String? settingsLabel;
    Future<void> Function()? openSettings;

    switch (failure.error) {
      case LocationError.serviceDisabled:
        icon = Icons.location_off_rounded;
        title = ar ? 'يرجى تفعيل خدمة الموقع' : 'Please enable location services';
        message = ar
            ? 'نحتاج إلى موقعك لتحديد اتجاه القبلة بدقة'
            : 'We need your location to accurately determine Qibla direction';
        settingsLabel = ar ? 'فتح إعدادات الموقع' : 'Open location settings';
        openSettings = _locationService.openLocationSettings;
      case LocationError.permissionDenied:
        icon = Icons.location_disabled_rounded;
        title = ar ? 'مطلوب إذن الموقع' : 'Location permission needed';
        message = ar
            ? 'اسمح بالوصول إلى الموقع لتحديد اتجاه القبلة'
            : 'Allow location access so we can work out the Qibla direction';
      case LocationError.permissionDeniedForever:
        icon = Icons.location_disabled_rounded;
        title = ar ? 'تم رفض إذن الموقع' : 'Location permission is blocked';
        message = ar
            ? 'فعّل إذن الموقع لهذا التطبيق من الإعدادات'
            : 'Enable the location permission for this app in Settings';
        settingsLabel = ar ? 'فتح إعدادات التطبيق' : 'Open app settings';
        openSettings = _locationService.openSettings;
      case LocationError.timeout:
        icon = Icons.gps_not_fixed_rounded;
        title = ar ? 'تعذر تحديد موقعك' : "Couldn't find your location";
        message = ar
            ? 'تأكد من تشغيل GPS وحاول مرة أخرى، ويفضل في مكان مفتوح'
            : 'Make sure GPS is on and try again, ideally outdoors';
      case LocationError.unknown:
        icon = Icons.error_outline_rounded;
        title = ar ? 'تعذر الحصول على الموقع' : "Couldn't get your location";
        message = ar
            ? 'حدث خطأ غير متوقع. حاول مرة أخرى'
            : 'Something went wrong. Please try again';
    }

    final labelStyle = TextStyle(
      fontFamily: ar ? 'Amiri' : 'Inter',
      fontWeight: FontWeight.w600,
      fontSize: 16,
    );
    final primaryStyle = ElevatedButton.styleFrom(
      backgroundColor: AppConstants.secondaryGold,
      foregroundColor: AppConstants.backgroundDark,
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 8,
      shadowColor: AppConstants.secondaryGold.withValues(alpha: 0.4),
    );
    void retry() {
      HapticFeedback.lightImpact();
      _loadPosition();
    }

    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutBack,
        builder: (context, value, child) {
          return Transform.scale(
            scale: value,
            child: Opacity(opacity: value.clamp(0.0, 1.0), child: child),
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
                child: Icon(icon, color: AppConstants.error, size: 56),
              ),
              const SizedBox(height: 24),
              Text(
                title,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  fontFamily: ar ? 'Amiri' : 'Inter',
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                message,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  fontFamily: ar ? 'Amiri' : 'Inter',
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              if (openSettings != null) ...[
                // Retrying cannot help until the user changes a setting, so the
                // settings shortcut is the primary action.
                ElevatedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    openSettings!();
                  },
                  icon: const Icon(Icons.settings_rounded),
                  label: Text(settingsLabel!, style: labelStyle),
                  style: primaryStyle,
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: retry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(ar ? 'إعادة المحاولة' : 'Retry'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppConstants.secondaryGold,
                  ),
                ),
              ] else
                ElevatedButton.icon(
                  onPressed: retry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(ar ? 'إعادة المحاولة' : 'Retry', style: labelStyle),
                  style: primaryStyle,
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

  Widget _buildCompassView() {
    final compassError = _compassError;
    if (compassError != null) return _buildCompassError(compassError);
    if (_noSensor) return _buildNoSensorState();

    final heading = _heading;
    if (heading == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppConstants.secondaryGold),
      );
    }

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          const SizedBox(height: 40),
          _buildStatusIndicator(_isAligned),
          if (_lowAccuracy) _buildCalibrationHint(),
          const SizedBox(height: 40),
          _buildCompassDial(_dialAngle, _qiblaDirection, _isAligned),
          const SizedBox(height: 50),
          _buildFooter(_isAligned, heading, _qiblaDirection),
          const SizedBox(height: 12),
          _buildDeclinationNote(),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildCalibrationHint() {
    return Padding(
      padding: const EdgeInsets.only(top: 12, left: 24, right: 24),
      child: Text(
        LocaleHelper.isArabic
            ? 'البوصلة تحتاج إلى معايرة: حرّك الهاتف على شكل الرقم 8'
            : 'Compass needs calibration: move your phone in a figure 8',
        style: TextStyle(
          color: Colors.orange,
          fontSize: 13,
          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  /// States that the heading on screen is corrected to true north, so the
  /// numbers shown match the Qibla bearing they are compared with.
  Widget _buildDeclinationNote() {
    final sign = _declination >= 0 ? '+' : '';
    final value = '$sign${_declination.toStringAsFixed(1)}°';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Text(
        LocaleHelper.isArabic
            ? 'الاتجاه مُصحَّح إلى الشمال الحقيقي (الانحراف المغناطيسي $value)'
            : 'Heading corrected to true north (magnetic declination $value)',
        style: TextStyle(
          color: Colors.white38,
          fontSize: 12,
          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
        ),
        textAlign: TextAlign.center,
      ),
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
              LocaleHelper.isArabic
                  ? 'تعذر قراءة البوصلة: $error'
                  : 'Error reading compass: $error',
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
                '${QiblaMath.angularDifference(direction, qiblaDirection).toStringAsFixed(1)}°',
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
