// lib/services/estimated_location_service.dart
// IP-based approximate location fallback when GPS is unavailable/denied.

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../utils/error_handler.dart';

/// Result from a location resolve attempt.
class LocationResult {
  final double latitude;
  final double longitude;

  /// 'device' = GPS/fused location; 'ipEstimate' = IP-based estimate.
  final String source;

  /// ISO 3166-1 alpha-2 country code (e.g. 'EG', 'SA', 'GB').
  /// Populated from the IP response; null for GPS-only results.
  final String? countryCode;

  const LocationResult({
    required this.latitude,
    required this.longitude,
    required this.source,
    this.countryCode,
  });
}

/// Fetches an approximate city-level location using the device's public IP.
///
/// Uses ipapi.co (unauthenticated JSON, rate-limited; city-level only).
/// **Privacy note:** only the public IP is sent; no GPS coordinates leave the device.
/// May be inaccurate when VPN, proxy, or mobile carrier NAT is active.
class EstimatedLocationService {
  static const _url = 'https://ipapi.co/json/';
  static const _timeout = Duration(seconds: 10);

  /// Returns [LocationResult] with source='ipEstimate', or null on failure.
  static Future<LocationResult?> fetchEstimatedLocation() async {
    try {
      final response = await http
          .get(Uri.parse(_url), headers: {'Accept': 'application/json'})
          .timeout(_timeout);

      if (response.statusCode != 200) {
        if (kDebugMode) {
          ErrorHandler.logWarning(
            '[EstimatedLocation] HTTP ${response.statusCode}',
          );
        }
        return null;
      }

      final body = jsonDecode(response.body) as Map<String, dynamic>;

      final lat = _toDouble(body['latitude']);
      final lng = _toDouble(body['longitude']);

      if (lat == null || lng == null) {
        if (kDebugMode) {
          ErrorHandler.logWarning(
            '[EstimatedLocation] Missing lat/lng in response',
          );
        }
        return null;
      }

      final countryCode = body['country_code'] as String?;

      if (kDebugMode) {
        ErrorHandler.logInfo(
          '[EstimatedLocation] Got location: $lat, $lng country=$countryCode',
        );
      }
      return LocationResult(
        latitude: lat,
        longitude: lng,
        source: 'ipEstimate',
        countryCode: countryCode,
      );
    } catch (e) {
      ErrorHandler.logError(
        '[EstimatedLocation] Failed to fetch: $e',
        error: e,
      );
      return null;
    }
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}
