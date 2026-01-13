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
import '../widgets/prayer_times_widget.dart';
import '../utils/locale_helper.dart';
import 'settings_screen.dart';
import 'app_selection_screen.dart';
import 'statistics_screen.dart';
import 'adhkar_screen.dart';
import 'daily_tasks_screen.dart';
import 'quran_screen.dart';
import 'qibla_screen.dart';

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

  // ignore: unused_field
  UserStatistics _stats = UserStatistics.initial();
  List<BlockedApp> _blockedApps = [];
  // ignore: unused_field
  // ignore: unused_field
  bool _isLoading = true;

  // Cache for app icons to prevent repeated fetching
  final Map<String, ApplicationWithIcon> _appIconCache = {};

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

    final stats = await StorageService.loadStatisticsAsync();
    final blockedApps = StorageService.loadBlockedApps();

    if (!mounted) return;

    setState(() {
      _stats = stats;
      _blockedApps = blockedApps;
      _isLoading = false;
    });

    // Load icons in background
    _preloadAppIcons(blockedApps);
  }

  Future<void> _preloadAppIcons(List<BlockedApp> apps) async {
    for (final app in apps) {
      if (_appIconCache.containsKey(app.packageName)) continue;

      try {
        final application = await DeviceApps.getApp(app.packageName, true);
        if (application is ApplicationWithIcon) {
          if (mounted) {
            setState(() {
              _appIconCache[app.packageName] = application;
            });
          }
        }
      } catch (e) {
        // Ignore errors for specific apps
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      appBar: _buildAppBar(),
      body: _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppConstants.backgroundDark,
      elevation: 0,
      automaticallyImplyLeading: false,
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
              // const Text(
              //   'HISN',
              //   style: TextStyle(
              //     fontFamily: 'Inter',
              //     fontSize: 20,
              //     fontWeight: FontWeight.w700,
              //     letterSpacing: 2,
              //     color: AppConstants.textPrimary,
              //   ),
              // ),
              Text(
                LocaleHelper.isArabic
                    ? TimingService().getGreeting()
                    : TimingService().getGreetingEn(),
                style: LocaleHelper.isArabic
                    ? AppThemes.arabicSmall.copyWith(
                        color: AppConstants.secondaryGold,
                      )
                    : const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.secondaryGold,
                      ),
                textDirection: LocaleHelper.isArabic
                    ? TextDirection.rtl
                    : TextDirection.ltr,
              ),
              // Text(
              //   TimingService().getTimeLabel(),
              //   style: const TextStyle(
              //     fontFamily: 'Inter',
              //     fontSize: 11,
              //     color: AppConstants.textSecondary,
              //   ),
              // ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.settings_outlined),
          color: AppConstants.textSecondary,
          onPressed: () => _navigateTo(const SettingsScreen()),
        ),
      ],
    );
  }

  // Widget _buildLoadingState() {
  //   return const Center(
  //     child: CircularProgressIndicator(color: AppConstants.primaryGreen),
  //   );
  // }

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
            const PrayerTimesWidget(),
            const SizedBox(height: 20),
            // const SizedBox(height: 10),
            // const _PermissionStatusCard(),
            // const SizedBox(height: 5),
            _buildProtectedAppsSection(),
            const SizedBox(height: 10),
            _buildAddAppsButton(),
            const SizedBox(height: 20),
            _buildQuickActionsSection(),
            // const SizedBox(height: 5),
            // _buildRecentContentSection(),
            const SizedBox(height: 20),
            _buildFooterText(),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          LocaleHelper.isArabic ? 'إجراءات سريعة' : 'QUICK ACTIONS',
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppConstants.textSecondary,
            letterSpacing: LocaleHelper.isArabic ? 0 : 1.2,
          ),
        ),
        const SizedBox(height: 15),
        Row(
          children: [
            Expanded(
              child: _buildQuickActionCard(
                icon: Icons.menu_book_rounded,
                title: 'Quran',
                titleAr: 'القرآن',
                color: AppConstants.success,
                onTap: () => _navigateTo(const QuranScreen()),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildQuickActionCard(
                icon: Icons.auto_awesome_rounded,
                title: 'Adhkar',
                titleAr: 'الأذكار',
                color: AppConstants.primaryGreen,
                onTap: () => _navigateTo(const AdhkarScreen()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildQuickActionCard(
                icon: Icons.check_circle_outline_rounded,
                title: 'Daily Tasks',
                titleAr: 'المهام اليومية',
                color: AppConstants.secondaryGold,
                onTap: () => _navigateTo(const DailyTasksScreen()),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildQuickActionCard(
                icon: Icons.stacked_bar_chart_rounded,
                title: 'This Week\'s stats',
                titleAr: 'إحصائيات هذا الأسبوع',
                color: const Color.fromARGB(255, 102, 55, 212),
                onTap: () => _navigateTo(const StatisticsScreen()),
              ),
            ),
            // const Expanded(child: SizedBox()), // Placeholder for future card
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildQuickActionCard(
                icon: Icons.explore_rounded,
                title: 'Qibla',
                titleAr: 'القبلة',
                color: const Color(0xFFE91E63),
                onTap: () => _navigateTo(const QiblaScreen()),
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(child: SizedBox()), // Spacer for alignment
          ],
        ),
      ],
    );
  }

  Widget _buildQuickActionCard({
    required IconData icon,
    required String title,
    required String titleAr,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              color.withValues(alpha: 0.15),
              AppConstants.backgroundMid.withValues(alpha: 0.2),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(height: 12),
            Text(
              LocaleHelper.isArabic ? titleAr : title,
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppConstants.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProtectedAppsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          LocaleHelper.isArabic ? 'التطبيقات المحمية' : 'PROTECTED APPS',
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppConstants.textSecondary,
            letterSpacing: LocaleHelper.isArabic ? 0 : 1.2,
          ),
        ),
        const SizedBox(height: 10),
        if (_blockedApps.isEmpty)
          _buildEmptyAppsState()
        else
          SizedBox(
            height: 90,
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
          Expanded(
            child: Text(
              LocaleHelper.isArabic
                  ? 'لا توجد تطبيقات محمية.\nأضف تطبيقات لتبدأ ببناء حصنك!'
                  : 'No apps protected yet.\nAdd apps to start building your fortress!',
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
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
            child: _appIconCache.containsKey(app.packageName)
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.memory(
                      _appIconCache[app.packageName]!.icon,
                      fit: BoxFit.cover,
                    ),
                  )
                : const Icon(
                    Icons.apps_rounded,
                    color: AppConstants.textSecondary,
                    size: 28,
                  ),
          ),
          const SizedBox(height: 8),
          Text(
            app.appName,
            style: TextStyle(
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
              fontSize: 11,
              color: AppConstants.textSecondary,
            ),
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            textDirection: LocaleHelper.isArabic
                ? TextDirection.rtl
                : TextDirection.ltr,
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
        label: Text(
          LocaleHelper.isArabic ? 'إضافة المزيد من التطبيقات' : 'Add More Apps',
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
          ),
        ),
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
      padding: const EdgeInsets.all(15),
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
