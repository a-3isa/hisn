// lib/services/app_monitor_service.dart
// Service for monitoring app usage and triggering overlays (Android)

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:device_apps/device_apps.dart';

import '../models/blocked_app.dart';
import 'storage_service.dart';

/// AppMonitorService handles monitoring of blocked apps on Android.
///
/// Uses platform channels to communicate with native Android code
/// for usage stats access and overlay display.
class AppMonitorService extends ChangeNotifier {
  /// Singleton instance
  static final AppMonitorService _instance = AppMonitorService._internal();
  factory AppMonitorService() => _instance;
  AppMonitorService._internal();

  /// Initialization state tracking
  bool _isInitialized = false;

  /// Check if app monitor service is initialized
  bool get isInitialized => _isInitialized;

  /// Platform channel for native communication
  static const MethodChannel _channel = MethodChannel('com.hesn.app/monitor');

  /// List of blocked apps
  List<BlockedApp> _blockedApps = [];

  /// Whether monitoring is currently active
  bool _isMonitoring = false;

  /// Callback for when a blocked app is detected
  Function(String packageName)? onBlockedAppDetected;

  /// Initialize the service with blocked apps
  /// Returns early if already initialized to prevent redundant setup.
  Future<void> initialize(List<BlockedApp> blockedApps) async {
    // Early return if already initialized
    if (_isInitialized) {
      if (kDebugMode) {
        print('[AppMonitorService] Already initialized, skipping');
      }
      return;
    }

    _blockedApps = blockedApps;
    if (kDebugMode) {
      print(
        '[AppMonitorService] Initialized with ${blockedApps.length} blocked apps',
      );
    }

    // Set up method call handler to receive calls from native service
    // showInterruptionOverlay calls from the AccessibilityService at any time
    _channel.setMethodCallHandler(_handleMethodCall);
    if (kDebugMode) {
      print('[AppMonitorService] Method call handler set up');
    }

    await _syncToNative();

    _isInitialized = true;
  }

  /// Update the blocked apps list
  void updateBlockedApps(List<BlockedApp> apps) {
    _blockedApps = apps;

    // If currently monitoring, restart to apply changes
    if (_isMonitoring) {
      stopMonitoring();
      startMonitoring();
    } else if (apps.isNotEmpty) {
      // If not monitoring but we now have apps, start monitoring!
      startMonitoring();
    }

    if (kDebugMode) {
      print(
        '[AppMonitorService] Updated blocked apps list (${apps.length} apps)',
      );
    }
  }

  /// Request usage stats permission (required for app monitoring)
  ///
  /// Returns true if permission is granted.
  Future<bool> requestPermissions() async {
    try {
      final bool granted = await _channel.invokeMethod(
        'requestUsageStatsPermission',
      );
      if (kDebugMode) {
        print('[AppMonitorService] Usage stats permission: $granted');
      }
      return granted;
    } on PlatformException catch (e) {
      if (kDebugMode) {
        print(
          '[AppMonitorService] Error requesting usage stats permission: ${e.message}',
        );
      }
      return false;
    } on MissingPluginException {
      // Platform channel not implemented (iOS or desktop)
      if (kDebugMode) {
        print('[AppMonitorService] Platform channel not available');
      }
      return false;
    }
  }

  /// Check if usage stats permission is granted
  Future<bool> hasUsageStatsPermission() async {
    try {
      final bool hasPermission = await _channel.invokeMethod(
        'hasUsageStatsPermission',
      );
      return hasPermission;
    } on PlatformException catch (e) {
      if (kDebugMode) {
        print('[AppMonitorService] Error checking permission: ${e.message}');
      }
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Check if overlay permission is granted
  Future<bool> canDrawOverlays() async {
    try {
      final bool canDraw = await _channel.invokeMethod('canDrawOverlays');
      return canDraw;
    } on PlatformException catch (e) {
      if (kDebugMode) {
        print(
          '[AppMonitorService] Error checking overlay permission: ${e.message}',
        );
      }
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Request overlay permission
  Future<void> requestOverlayPermission() async {
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } on PlatformException catch (e) {
      if (kDebugMode) {
        print(
          '[AppMonitorService] Error requesting overlay permission: ${e.message}',
        );
      }
    } on MissingPluginException {
      if (kDebugMode) {
        print('[AppMonitorService] Platform channel not available');
      }
    }
  }

  /// Start monitoring for blocked apps
  Future<void> startMonitoring() async {
    if (kDebugMode) {
      print('[AppMonitorService] startMonitoring() called');
    }

    // Check Native Service Status First (Idempotency)
    try {
      final bool nativeRunning =
          await _channel.invokeMethod('isMonitorServiceRunning') ?? false;
      if (nativeRunning) {
        if (kDebugMode) {
          print(
            '[AppMonitorService] Native service already running, skipping start',
          );
        }
        _isMonitoring = true; // Sync local state
        _channel.setMethodCallHandler(
          _handleMethodCall,
        ); // Ensure handler is set
        return;
      }
    } catch (e) {
      // Ignore error and proceed
      if (kDebugMode) {
        print('[AppMonitorService] Error checking native status: $e');
      }
    }

    if (_isMonitoring) {
      if (kDebugMode) {
        print('[AppMonitorService] Already monitoring (local check)');
      }
      return;
    }

    if (_blockedApps.isEmpty) {
      if (kDebugMode) {
        print(
          '[AppMonitorService] ❌ No apps to monitor - _blockedApps is EMPTY',
        );
      }
      return;
    }

    // Check Permissions (Safety)
    final bool hasUsage = await hasUsageStatsPermission();
    final bool hasOverlay = await canDrawOverlays();

    if (!hasUsage || !hasOverlay) {
      if (kDebugMode) {
        print(
          '[AppMonitorService] ❌ Missing permissions (Usage: $hasUsage, Overlay: $hasOverlay), aborting start',
        );
      }
      // We cannot start if permissions are missing.
      // Retrying later or relying on UI prompts.
      return;
    }

    try {
      // Get package names of enabled blocked apps
      final enabledPackages = _blockedApps
          .where((app) => app.isEnabled)
          .map((app) => app.packageName)
          .toList();

      if (kDebugMode) {
        print(
          '[AppMonitorService] Blocked apps: ${_blockedApps.map((a) => "${a.appName}(enabled=${a.isEnabled})").toList()}',
        );
        print('[AppMonitorService] Enabled packages: $enabledPackages');
      }

      if (enabledPackages.isEmpty) {
        if (kDebugMode) {
          print('[AppMonitorService] ❌ No enabled apps to monitor');
        }
        return;
      }

      if (kDebugMode) {
        print(
          '[AppMonitorService] ✓ Calling native startMonitoring with ${enabledPackages.length} packages',
        );
      }

      await _channel.invokeMethod('startMonitoring', {
        'packages': enabledPackages,
      });

      _isMonitoring = true;
      if (kDebugMode) {
        print(
          '[AppMonitorService] ✓ Started monitoring ${enabledPackages.length} apps: $enabledPackages',
        );
      }

      // Set up method call handler for callbacks from native
      _channel.setMethodCallHandler(_handleMethodCall);
    } on PlatformException catch (e) {
      if (kDebugMode) {
        print('[AppMonitorService] ❌ Error starting monitoring: ${e.message}');
      }
    } on MissingPluginException {
      if (kDebugMode) {
        print('[AppMonitorService] ❌ Platform channel not available');
      }
    }
  }

  /// Check if the native monitor service is already running
  Future<bool> isMonitorServiceRunning() async {
    try {
      final bool isRunning = await _channel.invokeMethod(
        'isMonitorServiceRunning',
      );
      return isRunning;
    } on PlatformException catch (e) {
      if (kDebugMode) {
        print(
          '[AppMonitorService] Error checking service status: ${e.message}',
        );
      }
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Stop monitoring for blocked apps
  Future<void> stopMonitoring() async {
    if (!_isMonitoring) {
      if (kDebugMode) {
        print('[AppMonitorService] Not currently monitoring');
      }
      return;
    }

    try {
      await _channel.invokeMethod('stopMonitoring');
      _isMonitoring = false;
      if (kDebugMode) {
        print('[AppMonitorService] Stopped monitoring');
      }
    } on PlatformException catch (e) {
      if (kDebugMode) {
        print('[AppMonitorService] Error stopping monitoring: ${e.message}');
      }
    } on MissingPluginException {
      if (kDebugMode) {
        print('[AppMonitorService] Platform channel not available');
      }
    }
  }

  /// Callback for when interruption overlay is requested by native service
  Function()? _onInterruptionRequested;

  /// Whether there's a pending interruption request
  bool _hasPendingInterruption = false;

  /// Setter for the interruption callback that also processes any pending requests
  set onInterruptionRequested(Function()? callback) {
    _onInterruptionRequested = callback;
    if (kDebugMode) {
      print(
        '[AppMonitorService] Interruption callback set: ${callback != null}',
      );
    }

    // Process pending interruption if callback was just set
    if (callback != null && _hasPendingInterruption) {
      if (kDebugMode) {
        print('[AppMonitorService] Processing pending interruption request');
      }
      _hasPendingInterruption = false;
      // Use a small delay to ensure the UI is ready
      Future.delayed(const Duration(milliseconds: 300), () {
        callback();
      });
    }
  }

  /// Callback for when content navigation is requested by native service
  Function(Map<String, dynamic>)? onNavigationRequested;

  /// Handle method calls from native code
  Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onBlockedAppOpened':
        final String packageName = call.arguments['packageName'];
        if (kDebugMode) {
          print('[AppMonitorService] Blocked app detected: $packageName');
        }
        onBlockedAppDetected?.call(packageName);
        break;
      case 'showInterruptionOverlay':
        if (kDebugMode) {
          print('[AppMonitorService] Show interruption overlay requested');
        }
        if (_onInterruptionRequested != null) {
          _onInterruptionRequested!();
        } else {
          if (kDebugMode) {
            print('[AppMonitorService] Callback not set, queuing interruption');
          }
          _hasPendingInterruption = true;
        }
        break;
      case 'navigateToContent':
        if (kDebugMode) {
          print(
            '[AppMonitorService] Navigation requested from MainActivity: ${call.arguments}',
          );
        }
        if (onNavigationRequested != null) {
          try {
            // Handle both warm start (from MainActivity) and other navigation requests
            final args = call.arguments is Map
                ? Map<String, dynamic>.from(call.arguments)
                : <String, dynamic>{};

            if (kDebugMode) {
              print(
                '[AppMonitorService] Invoking navigation callback with args: $args',
              );
            }

            onNavigationRequested!(args);
          } catch (e) {
            if (kDebugMode) {
              print('[AppMonitorService] Error parsing nav args: $e');
            }
          }
        } else {
          if (kDebugMode) {
            print('[AppMonitorService] Navigation callback not set yet');
          }
        }
        break;
      default:
        if (kDebugMode) {
          print('[AppMonitorService] Unknown method: ${call.method}');
        }
    }
  }

  /// Toggle app blockage status and sync to native service
  Future<void> toggleAppBlock(BlockedApp app) async {
    final index = _blockedApps.indexWhere(
      (a) => a.packageName == app.packageName,
    );
    if (index >= 0) {
      // Remove
      _blockedApps.removeAt(index);
      // Save the entire list
      await StorageService.saveBlockedApps(_blockedApps);
    } else {
      // Add (check limit)
      if (_blockedApps.length < 3) {
        _blockedApps.add(app);
        // Save the entire list
        await StorageService.saveBlockedApps(_blockedApps);
      }
    }

    // Sync list for native service
    await _syncToNative();

    // Check if we need to start monitoring (if not already running and we have apps)
    if (!_isMonitoring && _blockedApps.isNotEmpty) {
      if (kDebugMode) {
        print('[AppMonitorService] Auto-starting monitoring after app toggle');
      }
      await startMonitoring();
    }

    notifyListeners();
  }

  /// Sync blocked packages list to storage for native service
  Future<void> _syncToNative() async {
    final packageNames = _blockedApps.map((a) => a.packageName).toList();
    await StorageService.saveBlockedAppsListForNative(packageNames);
  }

  /// Check if a specific package is in the blocked list
  bool isAppBlocked(String packageName) {
    return _blockedApps.any(
      (app) => app.packageName == packageName && app.isEnabled,
    );
  }

  /// Get blocked app details by package name
  BlockedApp? getBlockedApp(String packageName) {
    try {
      return _blockedApps.firstWhere((app) => app.packageName == packageName);
    } catch (_) {
      return null;
    }
  }

  /// Show the overlay with content
  ///
  /// This triggers the native overlay to appear with the given content.
  Future<void> showOverlay({
    required String arabic,
    required String english,
    required String reference,
    int displayDuration = 5,
  }) async {
    try {
      await _channel.invokeMethod('showOverlay', {
        'arabic': arabic,
        'english': english,
        'reference': reference,
        'duration': displayDuration,
      });
      if (kDebugMode) {
        print('[AppMonitorService] Overlay shown');
      }
    } on PlatformException catch (e) {
      if (kDebugMode) {
        print('[AppMonitorService] Error showing overlay: ${e.message}');
      }
    } on MissingPluginException {
      if (kDebugMode) {
        print('[AppMonitorService] Platform channel not available');
      }
    }
  }

  /// Hide the overlay
  Future<void> hideOverlay() async {
    try {
      await _channel.invokeMethod('hideOverlay');
      if (kDebugMode) {
        print('[AppMonitorService] Overlay hidden');
      }
    } on PlatformException catch (e) {
      if (kDebugMode) {
        print('[AppMonitorService] Error hiding overlay: ${e.message}');
      }
    } on MissingPluginException {
      if (kDebugMode) {
        print('[AppMonitorService] Platform channel not available');
      }
    }
  }

  /// Get the current foreground app package name
  Future<String?> getCurrentForegroundApp() async {
    try {
      final String? packageName = await _channel.invokeMethod(
        'getForegroundApp',
      );
      return packageName;
    } on PlatformException catch (e) {
      if (kDebugMode) {
        print('[AppMonitorService] Error getting foreground app: ${e.message}');
      }
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Cached list of installed apps for faster UI loading
  List<Application>? _cachedInstalledApps;

  /// Future for deduplicating fetch requests
  Future<List<Application>>? _fetchFuture;

  /// Preload installed apps in the background
  /// Call this early (e.g., during onboarding) to populate the cache
  Future<void> preloadInstalledApps() async {
    // Trigger fetch to populate cache
    // We don't need the result here
    await getInstalledApps();
  }

  /// Get list of installed apps (uses cache if available)
  Future<List<Application>> getInstalledApps() {
    // Return cached apps if available
    if (_cachedInstalledApps != null) {
      if (kDebugMode) {
        print(
          '[AppMonitorService] Returning ${_cachedInstalledApps!.length} cached apps',
        );
      }
      return Future.value(_cachedInstalledApps!);
    }

    // Return pending future if already fetching
    if (_fetchFuture != null) {
      if (kDebugMode) {
        print('[AppMonitorService] Joining existing app fetch request');
      }
      return _fetchFuture!;
    }

    if (kDebugMode) {
      print('[AppMonitorService] Starting fresh app fetch');
    }

    _fetchFuture =
        DeviceApps.getInstalledApplications(
              includeAppIcons: true,
              includeSystemApps: true,
              onlyAppsWithLaunchIntent: true,
            )
            .then((apps) {
              _cachedInstalledApps = apps;
              _fetchFuture = null; // Clear future references
              if (kDebugMode) {
                print(
                  '[AppMonitorService] Fetched and cached ${apps.length} apps',
                );
              }
              return apps;
            })
            .catchError((e) {
              if (kDebugMode) {
                print('[AppMonitorService] Error getting installed apps: $e');
              }
              _fetchFuture = null; // Clear future on error so we can retry
              return <Application>[]; // Return empty list on error
            });

    return _fetchFuture!;
  }

  /// Check if currently monitoring
  bool get isMonitoring => _isMonitoring;

  /// Get the list of blocked apps
  List<BlockedApp> get blockedApps => List.unmodifiable(_blockedApps);

  /// Get count of enabled blocked apps
  int get enabledAppsCount => _blockedApps.where((app) => app.isEnabled).length;
}
