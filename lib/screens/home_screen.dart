// lib/screens/home_screen.dart
// Main dashboard screen showing stats, protected apps, and quick actions

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:device_apps/device_apps.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';

import '../utils/constants.dart';
import '../utils/themes.dart';
import '../services/services.dart';
import '../models/blocked_app.dart';
import '../models/user_statistics.dart';
import '../widgets/content_card.dart';
import 'settings_screen.dart';
import 'app_selection_screen.dart';
import 'statistics_screen.dart';

/// HomeScreen is the main dashboard of the app.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const MethodChannel _statsChannel = MethodChannel(
    'com.hesn.app/stats',
  );

  late UserStatistics _stats;
  late List<BlockedApp> _blockedApps;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setupStatsListener();
    _loadData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Reload data when app returns to foreground (after user dismissed overlay)
    if (state == AppLifecycleState.resumed) {
      _loadData();
    }
  }

  /// Set up method channel listener for statistics updates from native code
  void _setupStatsListener() {
    _statsChannel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onStatsUpdated') {
        // Native code has updated stats (e.g., user interacted with overlay)
        // Reload the data to reflect changes
        _loadData();
      }
    });
  }

  Future<void> _loadData() async {
    if (!mounted) return;

    setState(() => _isLoading = true);

    _stats = StorageService.loadStatistics();
    _blockedApps = StorageService.loadBlockedApps();

    if (!mounted) return;
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      appBar: _buildAppBar(),
      body: _isLoading ? _buildLoadingState() : _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppConstants.backgroundDark,
      elevation: 0,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppConstants.primaryGreen.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.shield_rounded,
              color: AppConstants.primaryGreen,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'HESN',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                  color: AppConstants.textPrimary,
                ),
              ),
              Text(
                TimingService().getTimeLabel(),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  color: AppConstants.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.bar_chart_rounded),
          color: AppConstants.primaryGreen,
          onPressed: () => _navigateTo(const StatisticsScreen()),
        ),
        IconButton(
          icon: const Icon(Icons.settings_outlined),
          color: AppConstants.textSecondary,
          onPressed: () => _navigateTo(const SettingsScreen()),
        ),
      ],
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: CircularProgressIndicator(color: AppConstants.primaryGreen),
    );
  }

  Widget _buildBody() {
    return RefreshIndicator(
      onRefresh: _loadData,
      color: AppConstants.primaryGreen,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildWelcomeCard(),
            const SizedBox(height: 20),
            const _PermissionStatusCard(),
            const SizedBox(height: 20),
            _buildStatsCard(),
            const SizedBox(height: 24),
            _buildProtectedAppsSection(),
            const SizedBox(height: 24),
            _buildAddAppsButton(),
            const SizedBox(height: 24),
            _buildRecentContentSection(),
            const SizedBox(height: 16),
            _buildFooterText(),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomeCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppConstants.primaryGreen.withValues(alpha: 0.2),
            AppConstants.backgroundMid.withValues(alpha: 0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppConstants.primaryGreen.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  TimingService().getGreeting(),
                  style: AppThemes.arabicSmall.copyWith(
                    color: AppConstants.secondaryGold,
                  ),
                  textDirection: TextDirection.rtl,
                ),
                const SizedBox(height: 4),
                const Text(
                  'Your Spiritual Fortress',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppConstants.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _stats.streakMessage,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: AppConstants.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppConstants.primaryGreen.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '🔥 ${_stats.currentStreak}',
              style: const TextStyle(fontSize: 24),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: AppThemes.cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                '📊 This Week',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppConstants.textPrimary,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => _navigateTo(const StatisticsScreen()),
                child: const Text(
                  'See All',
                  style: TextStyle(
                    color: AppConstants.primaryGreen,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Interruptions
          _buildStatRow(
            label: 'Interruptions',
            value: '${_stats.weeklyTotalInterruptions}',
            progress: _stats.weeklyTotalInterruptions > 0 ? 1.0 : 0.0,
            color: AppConstants.primaryGreen,
          ),
          const SizedBox(height: 12),

          // Close rate
          _buildStatRow(
            label: 'Chose to close app',
            value:
                '${_stats.weeklyTimesClosedApp} (${_stats.weeklyCloseRateFormatted})',
            progress: _stats.weeklyCloseRate / 100,
            color: AppConstants.secondaryGold,
          ),
          const SizedBox(height: 12),

          // Content viewed
          _buildStatRow(
            label: 'Content viewed',
            value: '${_stats.weeklyUniqueContentViewed}',
            progress: _stats.weeklyUniqueContentViewed > 0 ? 0.7 : 0.0,
            color: AppConstants.backgroundMid,
          ),

          const SizedBox(height: 16),

          // // Encouragement
          // Container(
          //   padding: const EdgeInsets.all(12),
          //   decoration: BoxDecoration(
          //     color: AppConstants.primaryGreen.withValues(alpha: 0.1),
          //     borderRadius: BorderRadius.circular(12),
          //   ),
          //   child: Row(
          //     children: [
          //       const Text('💪', style: TextStyle(fontSize: 20)),
          //       const SizedBox(width: 12),
          //       Expanded(
          //         child: Text(
          //           _stats.encouragementMessage,
          //           style: const TextStyle(
          //             fontFamily: 'Inter',
          //             fontSize: 13,
          //             color: AppConstants.textPrimary,
          //           ),
          //         ),
          //       ),
          //     ],
          //   ),
          // ),
        ],
      ),
    );
  }

  Widget _buildStatRow({
    required String label,
    required String value,
    required double progress,
    required Color color,
  }) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: AppConstants.textSecondary,
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress.clamp(0, 1),
            minHeight: 6,
            backgroundColor: AppConstants.overlayLight,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  Widget _buildProtectedAppsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PROTECTED APPS',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppConstants.textSecondary,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 12),
        if (_blockedApps.isEmpty)
          _buildEmptyAppsState()
        else
          SizedBox(
            height: 100,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _blockedApps.length,
              itemBuilder: (context, index) {
                final app = _blockedApps[index];
                return _buildAppItem(app);
              },
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyAppsState() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppConstants.overlayLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppConstants.primaryGreen.withValues(alpha: 0.2),
          style: BorderStyle.solid,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.add_circle_outline,
            color: AppConstants.primaryGreen.withValues(alpha: 0.5),
            size: 40,
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Text(
              'No apps protected yet.\nAdd apps to start building your fortress!',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                color: AppConstants.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppItem(BlockedApp app) {
    return Container(
      width: 80,
      margin: const EdgeInsets.only(right: 12),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppConstants.overlayLight,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: app.isEnabled
                    ? AppConstants.primaryGreen.withValues(alpha: 0.5)
                    : Colors.transparent,
                width: 2,
              ),
            ),
            child: FutureBuilder<Application?>(
              future: DeviceApps.getApp(app.packageName, true),
              builder: (context, snapshot) {
                if (snapshot.hasData && snapshot.data is ApplicationWithIcon) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.memory(
                      (snapshot.data as ApplicationWithIcon).icon,
                      fit: BoxFit.cover,
                    ),
                  );
                }
                return const Icon(
                  Icons.apps_rounded,
                  color: AppConstants.textSecondary,
                  size: 28,
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Text(
            app.appName,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              color: AppConstants.textSecondary,
            ),
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildAddAppsButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => _navigateTo(const AppSelectionScreen()),
        icon: const Icon(Icons.add),
        label: const Text('Add More Apps'),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppConstants.primaryGreen,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildRecentContentSection() {
    final contentManager = ContentManager();
    final recentContent = contentManager.allContent.take(3).toList();

    if (recentContent.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'LATEST CONTENT',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppConstants.textSecondary,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 12),
        ...recentContent.map(
          (content) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ContentCard(content: content, compact: true),
          ),
        ),
      ],
    );
  }

  Widget _buildFooterText() {
    return Center(
      child: Text(
        'Building your spiritual fortress, one choice at a time',
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          color: AppConstants.textSecondary.withValues(alpha: 0.5),
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  void _navigateTo(Widget screen) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen))
        .then((_) => _loadData()); // Refresh on return
  }
}

class _PermissionStatusCard extends StatefulWidget {
  const _PermissionStatusCard();

  @override
  State<_PermissionStatusCard> createState() => _PermissionStatusCardState();
}

class _PermissionStatusCardState extends State<_PermissionStatusCard>
    with WidgetsBindingObserver {
  bool _usageGranted = false;
  bool _overlayGranted = false;
  bool _notificationGranted = false;
  bool _isChecking = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPermissions();
    }
  }

  /// Returns true if all permissions are granted
  bool get _allPermissionsGranted =>
      _usageGranted && _overlayGranted && _notificationGranted;

  Future<void> _checkPermissions() async {
    // Check Notification
    final notificationStatus = await Permission.notification.status;
    final overlayStatus = await Permission.systemAlertWindow.status;

    setState(() {
      _notificationGranted = notificationStatus.isGranted;
      _overlayGranted = overlayStatus.isGranted;
      // Usage stats check requires native code or a specific package like app_usage
      // For now we assume the user will manually verify - default to true
      _usageGranted = true; // Placeholder - requires native check
      _isChecking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Hide widget if still checking or if all permissions are granted
    if (_isChecking || _allPermissionsGranted) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppConstants.backgroundMid.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppConstants.textSecondary.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'REQUIRED PERMISSIONS',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppConstants.textSecondary,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 12),
          _buildPermissionRow(
            icon: Icons.data_usage_rounded,
            label: 'Usage Access',
            isGranted: _usageGranted,
            onTap: () => _openUsageAccessSettings(),
          ),
          const Divider(height: 16, color: Colors.white10),
          _buildPermissionRow(
            icon: Icons.layers_rounded,
            label: 'Display Over Apps',
            isGranted: _overlayGranted,
            onTap: () => _openOverlaySettings(),
          ),
          const Divider(height: 16, color: Colors.white10),
          _buildPermissionRow(
            icon: Icons.notifications_active_rounded,
            label: 'Notifications',
            isGranted: _notificationGranted,
            onTap: () async {
              final status = await Permission.notification.status;
              if (status.isPermanentlyDenied) {
                // Open app settings if permanently denied
                await openAppSettings();
              } else {
                // Request permission
                await Permission.notification.request();
              }
              _checkPermissions(); // Re-check after returning
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionRow({
    required IconData icon,
    required String label,
    required bool isGranted,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppConstants.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                color: AppConstants.textPrimary,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isGranted
                  ? AppConstants.primaryGreen.withValues(alpha: 0.2)
                  : AppConstants.error.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isGranted ? 'GRANTED' : 'FIX',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: isGranted
                        ? AppConstants.primaryGreen
                        : AppConstants.error,
                  ),
                ),
                if (!isGranted) ...[
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 8,
                    color: AppConstants.error,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openUsageAccessSettings() {
    const intent = AndroidIntent(
      action: 'android.settings.USAGE_ACCESS_SETTINGS',
      flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
    );
    intent.launch();
  }

  void _openOverlaySettings() {
    const intent = AndroidIntent(
      action: 'android.settings.action.MANAGE_OVERLAY_PERMISSION',
      flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
    );
    intent.launch();
  }
}
