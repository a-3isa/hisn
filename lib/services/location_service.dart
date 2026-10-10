import 'dart:async';

import 'package:geolocator/geolocator.dart';
import '../utils/error_handler.dart';

/// Describes why a location request failed.
enum LocationError {
  /// Location services (GPS) are turned off on the device.
  serviceDisabled,

  /// The user denied the location permission prompt.
  permissionDenied,

  /// The user permanently denied location permission (must open Settings).
  permissionDeniedForever,

  /// No fix arrived in time and there is no cached position to fall back on.
  timeout,

  /// An unexpected error occurred while getting the position.
  unknown,
}

/// Exception thrown by [LocationService] with a typed [error].
class LocationServiceException implements Exception {
  final LocationError error;
  final String message;

  const LocationServiceException(this.error, this.message);

  @override
  String toString() => 'LocationServiceException($error): $message';
}

class LocationService {
  static final LocationService _instance = LocationService._internal();

  factory LocationService() => _instance;

  LocationService._internal();

  /// Determine the current position of the device.
  ///
  /// Throws [LocationServiceException] with a typed [LocationError]
  /// so the UI can show the appropriate message for each case.
  Future<Position> determinePosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Test if location services are enabled.
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      ErrorHandler.logInfo('[LOC] Location services disabled');
      throw const LocationServiceException(
        LocationError.serviceDisabled,
        'Location services are disabled.',
      );
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        ErrorHandler.logInfo('[LOC] Location permission denied');
        throw const LocationServiceException(
          LocationError.permissionDenied,
          'Location permission was denied.',
        );
      }
    }

    if (permission == LocationPermission.deniedForever) {
      ErrorHandler.logInfo('[LOC] Location permission permanently denied');
      throw const LocationServiceException(
        LocationError.permissionDeniedForever,
        'Location permission is permanently denied. '
        'Please enable it in Settings.',
      );
    }

    // When we reach here, permissions are granted and we can
    // continue accessing the position of the device.
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(timeLimit: _fixTimeout),
      );
    } catch (e) {
      // A cached fix is plenty for Qibla and prayer times: moving a few
      // kilometres changes the bearing by well under a degree.
      final cached = await _lastKnownPosition();
      if (cached != null) {
        ErrorHandler.logWarning('[LOC] Using last known position: $e');
        return cached;
      }

      if (e is TimeoutException) {
        // Weak GPS signal is an expected condition, not a defect.
        ErrorHandler.logWarning('[LOC] Location request timed out');
        throw const LocationServiceException(
          LocationError.timeout,
          'Timed out waiting for a location fix.',
        );
      }

      ErrorHandler.logError("Error getting location: $e", error: e);
      throw LocationServiceException(
        LocationError.unknown,
        'Error getting location: $e',
      );
    }
  }

  /// How long to wait for a fresh fix before falling back to a cached one.
  static const Duration _fixTimeout = Duration(seconds: 15);

  Future<Position?> _lastKnownPosition() async {
    try {
      return await Geolocator.getLastKnownPosition();
    } catch (_) {
      return null;
    }
  }

  /// Open location settings
  Future<void> openSettings() async {
    await Geolocator.openAppSettings();
  }

  /// Open location service settings
  Future<void> openLocationSettings() async {
    await Geolocator.openLocationSettings();
  }
}
