// lib/services/app_monitor_service.dart
// Service for monitoring app usage and triggering overlays (Android)

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:device_apps/device_apps.dart';
import '../utils/error_handler.dart';

import '../models/blocked_app.dart';
import '../utils/constants.dart';
import 'storage_service.dart';

import 'dart:io';
import '../models/content_item.dart';
import 'content_scheduler.dart';
import '../utils/locale_helper.dart';
import 'analytics_service.dart';

/// AppMonitorService handles monitoring of blocked apps on Android.
///
/// This service is responsible for:
/// - Monitoring app usage to detect when blocked apps are opened
/// - Triggering overlay displays when blocked apps are detected
/// - Managing permissions (usage stats, overlay)
/// - Syncing app state between Flutter and native code
/// - Handling iOS App Group synchronization for content and settings
///
/// Uses platform channels to communicate with native Android code
/// for usage stats access and overlay display.
///
/// T046: Services communicate via event bus (MethodChannel / callbacks)—
/// no shared mutable state. Persistence via SharedPreferences.
///
/// **Architecture:**
/// - Singleton pattern ensures single instance across the app
/// - Notifies listeners when blocked apps are detected
/// - Maintains blocked apps list and syncs to native service
/// - On iOS, syncs content and settings to App Group for native extension access
///
/// **Lifecycle:**
/// 1. Initialize with blocked apps list
/// 2. Request necessary permissions
/// 3. Start monitoring (triggers native service)
/// 4. Receive callbacks when blocked apps detected
/// 5. Display overlay via native code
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
  static const MethodChannel _channel = MethodChannel('com.ahmed.app/monitor');

  /// iOS Shield Channel
  static const MethodChannel _iosShieldChannel = MethodChannel(
    'com.ahmed.app/ios_shield',
  );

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
    ErrorHandler.logInfo(
      '[MONITOR] Initialized with ${blockedApps.length} blocked apps',
    );

    // Set up method call handler to receive calls from native service
    // showInterruptionOverlay calls from the AccessibilityService at any time
    _channel.setMethodCallHandler(_handleMethodCall);

    // Set up iOS Method Channel handler only when Family Controls are used
    if (Platform.isIOS && AppConstants.useFamilyControls) {
      _iosShieldChannel.setMethodCallHandler(_handleIOSMethodCall);
    }

    if (kDebugMode) {
      print('[AppMonitorService] Method call handler set up');
    }

    // Sync blocked apps to native (Android uses this; iOS notification-only does not)
    await _syncToNative();

    // [NEW] Proactive Sync: Ensure App Group has latest ayah data on launch (iOS Family Controls only)
    if (Platform.isIOS && AppConstants.useFamilyControls) {
      try {
        final content = ContentScheduler().getScheduledContent();
        if (content != null) {
          await syncAyahDataToAppGroup(content);
          if (kDebugMode) {
            print('[AppMonitorService] Proactively synced ayah data on init');
          }
        }
      } catch (e) {
        ErrorHandler.logError(
          '[AppMonitorService] Error syncing on init: $e',
          error: e,
        );
      }
    }

    // [NEW] Proactive Sync: Ensure App Group has latest unlock duration on launch (iOS Family Controls only)
    if (Platform.isIOS && AppConstants.useFamilyControls) {
      try {
        final settings = StorageService.loadSettings();
        await syncUnlockDuration(settings.interruptionIntervalMinutes);
        if (kDebugMode) {
          print(
            '[AppMonitorService] Proactively synced unlock duration: ${settings.interruptionIntervalMinutes}m',
          );
        }
      } catch (e) {
        ErrorHandler.logError(
          '[AppMonitorService] Error syncing unlock duration on init: $e',
          error: e,
        );
      }
    }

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
      ErrorHandler.logInfo('[MONITOR] Usage stats permission: $granted');
      return granted;
    } on PlatformException catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] Error requesting usage stats permission: ${e.message}',
        error: e,
      );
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
    if (!Platform.isAndroid) return false; // Android-only permission
    try {
      final bool? hasPermission = await _channel.invokeMethod(
        'hasUsageStatsPermission',
      );
      return hasPermission ?? false;
    } on PlatformException catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] Error checking permission: ${e.message}',
        error: e,
      );
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Check if overlay permission is granted (Android only)
  Future<bool> canDrawOverlays() async {
    if (!Platform.isAndroid) return false; // Android-only permission
    try {
      final bool canDraw = await _channel.invokeMethod('canDrawOverlays');
      return canDraw;
    } on PlatformException catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] Error checking overlay permission: ${e.message}',
        error: e,
      );
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Request overlay permission (Android only)
  Future<void> requestOverlayPermission() async {
    if (!Platform.isAndroid) return; // Android-only permission
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } on PlatformException catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] Error requesting overlay permission: ${e.message}',
        error: e,
      );
    } on MissingPluginException {
      if (kDebugMode) {
        print('[AppMonitorService] Platform channel not available');
      }
    }
  }

  /// Open Accessibility Settings
  Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod('openAccessibilitySettings');
    } on PlatformException catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] Error opening accessibility settings: ${e.message}',
        error: e,
      );
    } on MissingPluginException {
      if (kDebugMode) {
        print('[AppMonitorService] Platform channel not available');
      }
    }
  }

  /// Request Android "Ignore battery optimizations" prompt for this app.
  Future<void> requestIgnoreBatteryOptimizations() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('requestIgnoreBatteryOptimizations');
    } on PlatformException catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] Error requesting battery optimization exemption: ${e.message}',
        error: e,
      );
    } on MissingPluginException {
      if (kDebugMode) {
        print('[AppMonitorService] Platform channel not available');
      }
    }
  }

  /// Record an absent platform channel without treating it as an error.
  ///
  /// `MissingPluginException` on this channel means we are running in a
  /// background isolate that has no plugin registrant — a normal condition for
  /// the FCM background handler, not a fault worth a Crashlytics report.
  void _logMissingChannel(String method) {
    ErrorHandler.logWarning(
      '[AppMonitorService] Channel unavailable for $method '
      '(background isolate without plugin registrant)',
    );
  }

  /// Fetch native health metrics and log them to local analytics.
  Future<void> logNativeServiceHealthSnapshot() async {
    if (!Platform.isAndroid) return;
    try {
      final raw = await _channel.invokeMethod<dynamic>(
        'getServiceHealthMetrics',
      );
      if (raw is! Map) return;

      final metrics = <String, dynamic>{};
      raw.forEach((key, value) {
        metrics[key.toString()] = value;
      });
      AnalyticsService().logServiceHealthSnapshot(metrics);
    } on MissingPluginException {
      _logMissingChannel('getServiceHealthMetrics');
    } catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] Error reading native health metrics: $e',
        error: e,
      );
    }
  }

  /// Start monitoring for blocked apps (Android only)
  Future<void> startMonitoring() async {
    if (!Platform.isAndroid) return;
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
    } on MissingPluginException {
      // Expected: background isolates (FCM handler, WorkManager callbacks) have
      // no plugin registrant, so this channel does not exist there. Reporting it
      // as an error floods Crashlytics on every background wake.
      _logMissingChannel('isMonitorServiceRunning');
    } catch (e) {
      // Ignore error and proceed
      ErrorHandler.logError(
        '[AppMonitorService] Error checking native status: $e',
        error: e,
      );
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
        ErrorHandler.logInfo(
          '[AppMonitorService] Enabled packages: $enabledPackages',
        );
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
      ErrorHandler.logInfo(
        '[AppMonitorService] Started monitoring ${enabledPackages.length} apps: $enabledPackages',
      );

      // Set up method call handler for callbacks from native
      _channel.setMethodCallHandler(_handleMethodCall);
    } on PlatformException catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] ❌ Error starting monitoring: ${e.message}',
        error: e,
      );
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
      ErrorHandler.logError(
        '[AppMonitorService] Error checking service status: ${e.message}',
        error: e,
      );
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
      ErrorHandler.logError(
        '[AppMonitorService] Error stopping monitoring: ${e.message}',
        error: e,
      );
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

  /// Callback/pending payload for native-triggered content navigation.
  Function(Map<String, dynamic>)? _onNavigationRequested;
  Map<String, dynamic>? _pendingNavigationArgs;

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

  /// Callback for when content navigation is requested by native service.
  set onNavigationRequested(Function(Map<String, dynamic>)? callback) {
    _onNavigationRequested = callback;
    if (kDebugMode) {
      print(
        '[AppMonitorService] Navigation callback set: ${callback != null} (pending=${_pendingNavigationArgs != null})',
      );
    }
    if (callback != null && _pendingNavigationArgs != null) {
      final pending = Map<String, dynamic>.from(_pendingNavigationArgs!);
      _pendingNavigationArgs = null;
      Future.delayed(const Duration(milliseconds: 50), () {
        callback(pending);
      });
    }
  }

  Function(Map<String, dynamic>)? get onNavigationRequested =>
      _onNavigationRequested;

  void _dispatchOrQueueNavigation(
    Map<String, dynamic> args, {
    required String source,
  }) {
    final callback = _onNavigationRequested;
    if (callback != null) {
      callback(args);
      return;
    }
    _pendingNavigationArgs = Map<String, dynamic>.from(args);
    if (kDebugMode) {
      print(
        '[AppMonitorService] Navigation callback not set; queued payload from $source: $_pendingNavigationArgs',
      );
    }
  }

  /// Handle method calls from native code
  Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onBlockedAppOpened':
        final args = call.arguments as Map<dynamic, dynamic>;
        final String packageName = args['packageName'];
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
        try {
          // Handle both warm start (from MainActivity) and other navigation requests.
          final args = call.arguments is Map
              ? Map<String, dynamic>.from(call.arguments)
              : <String, dynamic>{};

          if (kDebugMode) {
            print(
              '[AppMonitorService] Dispatching navigation callback with args: $args',
            );
          }

          _dispatchOrQueueNavigation(args, source: 'navigateToContent');
        } catch (e) {
          ErrorHandler.logError(
            '[AppMonitorService] Error parsing nav args: $e',
            error: e,
          );
        }
        break;
      case 'openHomeFromLauncher':
        final args = call.arguments is Map
            ? Map<String, dynamic>.from(call.arguments)
            : <String, dynamic>{};
        args['contentType'] ??= 'home';
        if (kDebugMode) {
          print(
            '[AppMonitorService] Launcher intent received via compatibility callback - reset navigation to home (callback=${_onNavigationRequested != null}, args=$args)',
          );
        }
        _dispatchOrQueueNavigation(args, source: 'openHomeFromLauncher');
        break;
      case 'scheduleNextOverlayContent':
        // Native overlay was dismissed; schedule next content so next overlay can show Quran or Adhkar (50/50)
        if (kDebugMode) {
          print(
            '[AppMonitorService] Scheduling next overlay content (requested from native)',
          );
        }
        try {
          // Mandatory reload: Ensure Flutter sees the index just updated by the native overlay/notification
          await StorageService.reloadNativePrefsForLastRead();
          await ContentScheduler().scheduleNextContent(
            force: true,
            refillOnly: true,
          );
          if (kDebugMode) {
            final content = ContentScheduler().getScheduledContent();
            print(
              '[AppMonitorService] Next content scheduled: ${content?.type} ${content?.id}',
            );
          }
        } catch (e) {
          ErrorHandler.logError(
            '[AppMonitorService] Error scheduling next content: $e',
            error: e,
          );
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
      ErrorHandler.logError(
        '[AppMonitorService] Error showing overlay: ${e.message}',
        error: e,
      );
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
      ErrorHandler.logError(
        '[AppMonitorService] Error hiding overlay: ${e.message}',
        error: e,
      );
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
      ErrorHandler.logError(
        '[AppMonitorService] Error getting foreground app: ${e.message}',
        error: e,
      );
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
    if (!Platform.isAndroid) return; // DeviceApps is Android-only
    // Trigger fetch to populate cache
    // We don't need the result here
    await getInstalledApps();
  }

  /// Get list of installed apps (uses cache if available, Android only)
  Future<List<Application>> getInstalledApps() {
    if (!Platform.isAndroid) {
      return Future.value([]); // DeviceApps is Android-only
    }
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

    // includeAppIcons stays false: with it enabled every launchable app's
    // full-resolution icon crossed the platform channel in a single reply, and
    // on devices with many apps that message was large enough to OOM inside
    // StandardMessageCodec.writeBytes. Icons are now loaded per package, on
    // demand, by the widgets that display them (see AppIcon / _preloadAppIcons).
    _fetchFuture =
        DeviceApps.getInstalledApplications(
              includeAppIcons: false,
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
              ErrorHandler.logError(
                '[AppMonitorService] Error getting installed apps: $e',
                error: e,
              );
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

  // ===========================================================================
  // iOS Screen Time & Shield Methods
  // ===========================================================================

  /// Check Screen Time authorization status (iOS only)
  Future<String> checkScreenTimeAuthorizationStatus() async {
    if (!Platform.isIOS) return "notApplicable";
    if (!AppConstants.useFamilyControls) return "notApplicable";

    try {
      final String status = await _iosShieldChannel.invokeMethod(
        'checkAuthorizationStatus',
      );
      return status;
    } catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] Error checking Screen Time auth status: $e',
        error: e,
      );
      return "error";
    }
  }

  /// Request Screen Time authorization (iOS only)
  Future<bool> requestScreenTimeAuthorization() async {
    if (!Platform.isIOS) return false;
    if (!AppConstants.useFamilyControls) return false;

    try {
      final bool granted =
          await _iosShieldChannel.invokeMethod('requestScreenTimeAuthorization')
              as bool;
      if (kDebugMode) {
        print('[AppMonitorService] Screen Time auth granted: $granted');
      }
      return granted;
    } on PlatformException catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] Error requesting Screen Time auth: $e',
        error: e,
      );
      return false;
    } catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] Error requesting Screen Time auth: $e',
        error: e,
      );
      return false;
    }
  }

  /// Present native iOS FamilyActivityPicker to select apps
  Future<List<String>> presentAppPicker() async {
    if (!Platform.isIOS) return [];

    try {
      final List<dynamic>? result = await _iosShieldChannel.invokeMethod(
        'presentAppPicker',
      );
      if (result != null) {
        return result.cast<String>();
      }
      return [];
    } on PlatformException catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] Error presenting app picker: $e',
        error: e,
      );
      // Rethrow so UI can handle specific errors (NO_SELECTION, PRIVACY_RESTRICTION, etc.)
      rethrow;
    }
  }

  /// Apply shields to specific bundle IDs (iOS only)
  Future<Map<String, dynamic>?> applyShields(List<String> appBundleIds) async {
    if (!Platform.isIOS) return null;

    try {
      final dynamic nativeResult = await _iosShieldChannel.invokeMethod(
        'applyShields',
        {'bundleIds': appBundleIds},
      );
      if (kDebugMode) {
        print(
          '[AppMonitorService] applyShields result for ${appBundleIds.length} apps: $nativeResult',
        );
      }

      // [NEW] Proactive Sync: Sync ayah data immediately after applying shields
      // Logic moved here from AppSelectionScreen to centralize it.
      try {
        // Ensure we have content to show
        var content = ContentScheduler().getScheduledContent();
        if (content == null) {
          if (kDebugMode) {
            print(
              '[AppMonitorService] No content scheduled, forcing schedule for shield sync',
            );
          }
          await ContentScheduler().scheduleNextContent(force: true);
          content = ContentScheduler().getScheduledContent();
        }

        if (content != null) {
          if (kDebugMode) {
            print(
              '[AppMonitorService] Syncing ayah data to App Group proactively',
            );
          }
          await syncAyahDataToAppGroup(content);
        }
      } catch (e) {
        ErrorHandler.logError(
          '[AppMonitorService] Error syncing ayah data during logic: $e',
          error: e,
        );
      }
      if (nativeResult is Map) {
        return Map<String, dynamic>.from(nativeResult);
      }
      return null;
    } on PlatformException catch (e) {
      if (e.code != 'NO_SELECTION') {
        ErrorHandler.logError(
          '[AppMonitorService] Error applying shields: $e',
          error: e,
        );
      }
      rethrow;
    }
  }

  /// Remove all shields (iOS only)
  Future<void> removeShields() async {
    if (!Platform.isIOS) return;

    try {
      await _iosShieldChannel.invokeMethod('removeShields');
      if (kDebugMode) {
        print('[AppMonitorService] Shields removed');
      }
    } on PlatformException catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] Error removing shields: $e',
        error: e,
      );
    }
  }

  /// Get Notification Payload (iOS -> Flutter)
  Future<Map<String, String>> getNotificationPayload() async {
    final content = StorageService.getNextScheduledContent();
    if (content == null) {
      return {};
    }
    return {
      'title': 'Time for Reflection',
      'body': content.arabic!,
      'contentType': content.contentType.name,
      'surahId': content.surahId.toString(),
      'ayahNum': content.ayahNum.toString(),
      'categoryName': content.categoryName,
    };
  }

  /// Get current Ayah data (Flutter -> iOS or iOS -> Flutter)
  Future<Map<String, dynamic>> getCurrentAyahData() async {
    final content = StorageService.getNextScheduledContent();
    if (content == null) {
      return {};
    }

    // Only format Quran content; leave Adhkar/Hisn as-is
    String formattedText = content.arabic ?? '';
    String formattedReference = content.reference;

    if (content.isQuran && content.ayahNum != null) {
      final isArabic = LocaleHelper.isArabic;

      // 1. Strip existing numbers from text
      final cleanText = LocaleHelper.stripAyahNumbers(formattedText);

      // 2. Append ornate bracket with ayah number
      final ayahNumFormatted = LocaleHelper.formatAyahNumber(
        content.ayahNum!,
        useArabicDigits: isArabic,
      );
      formattedText = '$cleanText $ayahNumFormatted';

      // 3. Format reference: "سورة {name} : {ayah}" or "Surah {name} : {ayah}"
      if (content.surahId != null) {
        final surahName = LocaleHelper.getSurahName(
          content.surahId!,
          isArabic: isArabic,
        );
        final ayahDisplay = isArabic
            ? LocaleHelper.toArabicDigits(content.ayahNum!)
            : content.ayahNum.toString();

        formattedReference = isArabic
            ? 'سورة $surahName : $ayahDisplay'
            : 'Surah $surahName : $ayahDisplay';
      }
    }

    return {
      'ayah_text': formattedText,
      'ayah_reference': formattedReference,
      'ayah_surah_id': content.surahId,
      'ayah_ayah_num': content.ayahNum,
      'ayah_category_name': content.categoryName,
      'content_type': content.contentType.name,
      'ayah_adhkar_id': content.adhkarId,
    };
  }

  /// Get current Ayah data for Shield (called by iOS via MethodChannel) (iOS -> Flutter)
  /// But here we implement the Flutter -> iOS sync direction as well
  Future<void> syncAyahDataToAppGroup(ContentItem content) async {
    if (!Platform.isIOS || !AppConstants.useFamilyControls) return;

    try {
      // Use getCurrentAyahData() to get formatted text/reference
      final formattedData = await getCurrentAyahData();

      await _iosShieldChannel.invokeMethod('syncAyahDataToAppGroup', {
        'ayah_text': formattedData['ayah_text'],
        'ayah_reference': formattedData['ayah_reference'],
        'ayah_surah_id': formattedData['ayah_surah_id'],
        'ayah_ayah_num': formattedData['ayah_ayah_num'],
        'ayah_category_name': formattedData['ayah_category_name'],
        'content_type': formattedData['content_type'],
        'ayah_adhkar_id': formattedData['ayah_adhkar_id'],
      });
      if (kDebugMode) {
        print('[AppMonitorService] Synced formatted ayah data to App Group');
      }
    } on PlatformException catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] Error syncing ayah data: $e',
        error: e,
      );
    }
  }

  /// Sync unlock duration to App Group
  Future<void> syncUnlockDuration(int minutes) async {
    if (!Platform.isIOS || !AppConstants.useFamilyControls) return;

    try {
      await _iosShieldChannel.invokeMethod('syncUnlockDuration', {
        'seconds': minutes * 60,
      });
      if (kDebugMode) {
        print(
          '[AppMonitorService] Synced unlock duration ($minutes min) to App Group',
        );
      }
    } on PlatformException catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] Error syncing unlock duration: $e',
        error: e,
      );
    }
  }

  /// Increment Ayah Progress (Triggered by iOS Unlock)
  /// Returns true if successful AND synced to App Group, false otherwise
  Future<bool> incrementAyahProgress() async {
    if (kDebugMode) {
      print(
        '[AppMonitorService] Incrementing Ayah progress (requested by proper method)',
      );
    }
    try {
      // 1. Force schedule next content (Mixed Quran/Hisn like Android)
      await ContentScheduler().scheduleNextContent(force: true);

      // 2. Verify content exists
      final content = ContentScheduler().getScheduledContent();
      if (content == null) {
        if (kDebugMode) {
          print('[AppMonitorService] ❌ Content scheduled but returned null');
        }
        return false;
      }

      // 3. STRICTLY verify sync to App Group
      // If this throws or fails, we must return false so iOS aborts unlock
      if (Platform.isIOS) {
        try {
          await syncAyahDataToAppGroup(content);
          if (kDebugMode) {
            print(
              '[AppMonitorService] ✅ Ayah increment successful & Synced: ${content.id}',
            );
          }
          return true;
        } catch (e) {
          ErrorHandler.logError(
            '[AppMonitorService] ❌ App Group sync failed: $e',
            error: e,
          );
          return false;
        }
      }

      return true; // Android/Other
    } catch (e) {
      ErrorHandler.logError(
        '[AppMonitorService] ❌ Error incrementing ayah: $e',
        error: e,
      );
      return false;
    }
  }

  Future<dynamic> _handleIOSMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'incrementAyahProgress':
        return await incrementAyahProgress();
      case 'getNotificationPayload':
        return await getNotificationPayload();
      case 'getUnlockDuration':
        // This direction (iOS -> Flutter) might not be needed if we sync down
        // But if iOS asks, we can answer.
        // Usually iOS reads from App Group directly.
        break;
      case 'getCurrentAyahData':
        // [NEW] Handle request from iOS for current ayah data fallback
        if (kDebugMode) {
          print('[AppMonitorService] iOS requested current ayah data');
        }
        return await getCurrentAyahData();
      case 'navigateToContent':
        if (kDebugMode) {
          print(
            '[AppMonitorService] iOS Navigation requested: ${call.arguments}',
          );
        }
        final args = call.arguments is Map
            ? Map<String, dynamic>.from(call.arguments)
            : <String, dynamic>{};
        _dispatchOrQueueNavigation(args, source: 'ios_navigateToContent');
        break;
      default:
        if (kDebugMode) {
          print('[AppMonitorService] Unknown iOS method: ${call.method}');
        }
    }
  }
}
