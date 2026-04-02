import 'package:geolocator/geolocator.dart';
import 'package:flutter/foundation.dart';
import '../utils/error_handler.dart';

/// Describes why a location request failed.
enum LocationError {
  /// Location services (GPS) are turned off on the device.
  serviceDisabled,

  /// The user denied the location permission prompt.
  permissionDenied,

  /// The user permanently denied location permission (must open Settings).
  permissionDeniedForever,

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
      if (kDebugMode) {
        print('Location services are disabled.');
      }
      throw const LocationServiceException(
        LocationError.serviceDisabled,
        'Location services are disabled.',
      );
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (kDebugMode) {
          print('Location permissions are denied');
        }
        throw const LocationServiceException(
          LocationError.permissionDenied,
          'Location permission was denied.',
        );
      }
    }

    if (permission == LocationPermission.deniedForever) {
      if (kDebugMode) {
        print(
          'Location permissions are permanently denied, we cannot request permissions.',
        );
      }
      throw const LocationServiceException(
        LocationError.permissionDeniedForever,
        'Location permission is permanently denied. '
        'Please enable it in Settings.',
      );
    }

    // When we reach here, permissions are granted and we can
    // continue accessing the position of the device.
    try {
      return await Geolocator.getCurrentPosition();
    } catch (e) {
      ErrorHandler.logError("Error getting location: $e", error: e);
      throw LocationServiceException(
        LocationError.unknown,
        'Error getting location: $e',
      );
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
