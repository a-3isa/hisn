// lib/services/permission_request_queue.dart
// Serializes permission_handler requests so two of them never overlap.

import 'dart:async';

import 'package:permission_handler/permission_handler.dart';

import '../utils/error_handler.dart';

/// Runs permission requests one at a time.
///
/// permission_handler throws
/// `PlatformException(PermissionHandler.PermissionManager, A request for
/// permissions is already running...)` when a second request starts before the
/// first resolves. Onboarding, home and settings all request permissions, and a
/// screen transition or an auto-request timer can easily overlap two of them —
/// that combination is a live crash in production.
///
/// Every call is queued behind the previous one and never throws: on failure it
/// falls back to the permission's current status so callers can keep their
/// simple `final status = await ...` shape.
class PermissionRequestQueue {
  PermissionRequestQueue._();

  static Future<void> _tail = Future<void>.value();

  /// Request [permission], waiting for any in-flight request to finish first.
  static Future<PermissionStatus> request(Permission permission) {
    final completer = Completer<PermissionStatus>();

    _tail = _tail.then((_) async {
      try {
        completer.complete(await permission.request());
      } catch (e, s) {
        ErrorHandler.logError(
          '[Permissions] request failed for $permission: $e',
          error: e,
          stackTrace: s,
        );
        completer.complete(await _safeStatus(permission));
      }
    });

    return completer.future;
  }

  static Future<PermissionStatus> _safeStatus(Permission permission) async {
    try {
      return await permission.status;
    } catch (_) {
      return PermissionStatus.denied;
    }
  }
}
