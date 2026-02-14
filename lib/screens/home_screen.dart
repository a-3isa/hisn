// lib/screens/home_screen.dart
// Main dashboard screen showing stats, protected apps, and quick actions

import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:device_apps/device_apps.dart';
import 'package:hisn/screens/surah_screen_new.dart';
import 'package:hisn/main.dart' show appRouteObserver;
import 'package:permission_handler/permission_handler.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:hisn/l10n/generated/app_localizations.dart';
import 'package:hijri/hijri_calendar.dart'; // Changed to hijri package

import '../utils/constants.dart';
import '../utils/themes.dart';
import 'hijri_calendar_screen.dart';
import '../services/services.dart';
import '../services/location_service.dart';
import '../services/prayer_service.dart';
import '../services/prayer_service_helper.dart';

import '../models/blocked_app.dart';
import '../models/user_statistics.dart';
import '../models/content_item.dart';
import '../models/quran_verse.dart';
import '../widgets/prayer_times_widget.dart';
import '../utils/locale_helper.dart';
import 'qibla_screen.dart';
import 'settings_screen.dart';
import 'app_selection_screen.dart';
import 'adhkar_screen.dart';

import 'quran_screen.dart';
import 'sebha_screen.dart';
import 'donation_screen.dart';

import '../services/database_service.dart';

/// HomeScreen is the main dashboard of the app.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver, RouteAware {
  static const MethodChannel _statsChannel = MethodChannel(
    'com.ahmed.app/stats',
  );

  // ignore: unused_field
  UserStatistics _stats = UserStatistics.initial();
  List<BlockedApp> _blockedApps = [];
  ContentItem? _lastReadChunk; // Changed from _lastReadVerse to support chunks
  // ignore: unused_field
  // ignore: unused_field
  bool _isLoading = true;
  bool _isAppsExpanded = false; // Track foldable state for apps section
  double spaceConstant = 0.018;
  // Cache for app icons to prevent repeated fetching
  final Map<String, ApplicationWithIcon> _appIconCache = {};
  QuranVerse? _lastReadVerse; // Restore for text display

  // OPTIMIZATION: Track last load time to debounce resume reloads
  DateTime? _lastLoadTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setupStatsListener();
    _loadData();
    // Check for battery optimization on 2nd launch
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkSecondLaunchBattery();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Subscribe to route changes so we can refresh when popping back
    appRouteObserver.subscribe(
      this,
      ModalRoute.of(context)! as ModalRoute<void>,
    );
  }

  Future<void> _checkSecondLaunchBattery() async {
    if (!Platform.isAndroid) return;
    final launchCount = StorageService.getAppLaunchCount();
    if (launchCount == 2) {
      final status = await Permission.ignoreBatteryOptimizations.status;
      if (!status.isGranted && mounted) {
        // Show prominent dialog
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            backgroundColor: AppConstants.backgroundDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                const Icon(
                  Icons.battery_alert_rounded,
                  color: AppConstants.primaryGreen,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    LocaleHelper.isArabic
                        ? 'تحسين موثوقية التطبيق'
                        : 'Improve App Reliability',
                    style: TextStyle(
                      fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppConstants.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            content: Text(
              LocaleHelper.isArabic
                  ? 'لضمان ظهور الأذكار في الوقت المحدد، يرجى استثناء التطبيق من تحسينات البطارية.'
                  : 'To ensure Athkar appear on time, please exclude the app from battery optimizations.',
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                fontSize: 14,
                color: AppConstants.textPrimary,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  LocaleHelper.isArabic ? 'لاحقاً' : 'Later',
                  style: const TextStyle(color: AppConstants.textSecondary),
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context);
                  await Permission.ignoreBatteryOptimizations.request();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.primaryGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  LocaleHelper.isArabic ? 'حسناً' : 'Grant',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    // OPTIMIZATION: Clear icon cache to release bitmap memory
    _appIconCache.clear();
    super.dispose();
  }

  /// Called when this route becomes the top route after another was popped.
  /// Ensures the last-read card refreshes when returning from the Quran reader.
  @override
  void didPopNext() {
    _loadLastReadVerse();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Reload data when app returns to foreground (after user dismissed overlay)
    if (state == AppLifecycleState.resumed) {
      // OPTIMIZATION: Throttle reloads to at most once per 30 seconds
      final now = DateTime.now();
      if (_lastLoadTime == null ||
          now.difference(_lastLoadTime!).inSeconds > 30) {
        _loadData();
      }
    }
  }

  /// Set up method channel listener for statistics updates from native code
  void _setupStatsListener() {
    _statsChannel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onStatsUpdated') {
        // Native code has updated stats (e.g., user interacted with overlay)
        // Reload the data to reflect changes
        await _loadData();
      } else if (call.method == 'onLastReadUpdated') {
        // Native overlay has updated the last displayed index (last ayah in chunk)
        // Refresh only the last read verse immediately (no throttle)
        if (mounted) {
          await _loadLastReadVerse();
        }
      }
    });
  }

  Future<void> _loadData() async {
    if (!mounted) return;

    _lastLoadTime = DateTime.now(); // OPTIMIZATION: Track load time

    final stats = await StorageService.loadStatisticsAsync();
    final blockedApps = StorageService.loadBlockedApps();

    if (!mounted) return;

    setState(() {
      _stats = stats;
      _blockedApps = blockedApps;
      _isLoading = false;
    });

    // Load last read chunk
    await _loadLastReadVerse();

    // Load icons in background
    await _preloadAppIcons(blockedApps);
  }

  // OPTIMIZATION: Batch load all icons, then single setState (Android only)
  Future<void> _preloadAppIcons(List<BlockedApp> apps) async {
    if (!Platform.isAndroid || apps.isEmpty) return;
    final Map<String, ApplicationWithIcon> newIcons = {};

    await Future.wait(
      apps.map((app) async {
        if (_appIconCache.containsKey(app.packageName)) return;

        try {
          final application = await DeviceApps.getApp(app.packageName, true);
          if (application is ApplicationWithIcon) {
            newIcons[app.packageName] = application;
          }
        } catch (e) {
          // Ignore errors for specific apps
        }
      }),
    );

    // Single setState for all icons
    if (mounted && newIcons.isNotEmpty) {
      setState(() => _appIconCache.addAll(newIcons));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Dependency on Localizations to force rebuild on language change
    Localizations.localeOf(context);
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: _buildAppBar(),
        body: _buildBody(),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final theme = Theme.of(context);
    // Initialize Hijri date
    final hijriDate = HijriCalendar.now();
    HijriCalendar.setLocal(LocaleHelper.isArabic ? 'ar' : 'en');

    return AppBar(
      backgroundColor: theme.appBarTheme.backgroundColor,
      elevation: 0,
      automaticallyImplyLeading: false,
      title: Row(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Tooltip(
              message: LocaleHelper.isArabic ? 'تبرع' : 'Donate',
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const DonationScreen(),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppConstants.primaryGreen.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.shield_rounded,
                        color: AppConstants.primaryGreen,
                        size: 20,
                      ),
                      // const SizedBox(height: 1),
                      Text(
                        LocaleHelper.isArabic ? 'تبرع' : 'Donate',
                        style: TextStyle(
                          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.primaryGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
            ],
          ),
        ],
      ),
      actions: [
        // Hijri Date Button
        TextButton(
          onPressed: () => _navigateTo(const HijriCalendarScreen()),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Text(
            hijriDate.toFormat(LocaleHelper.isArabic ? 'dd MMMM' : 'dd MMMM'),
            style: TextStyle(
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
              color: theme.textTheme.bodySmall?.color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.settings_outlined),
          color: theme.textTheme.bodySmall?.color,
          onPressed: () => _navigateTo(const SettingsScreen()),
        ),
        IconButton(
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.bar_chart_sharp),
              Positioned(
                bottom: -4,
                right: -4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppConstants.secondaryGold,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    LocaleHelper.isArabic ? 'قريباً' : 'Soon',
                    style: const TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                ),
              ),
            ],
          ),
          color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.5),
          onPressed: null,
        ),
      ],
    );
  }

  Widget _buildBody() {
    return RefreshIndicator(
      onRefresh: _loadData,
      color: AppConstants.primaryGreen,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          10,
          10,
          10,
          10 + MediaQuery.of(context).padding.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PrayerTimesWidget(forceRefresh: _lastLoadTime),
            _PermissionStatusCard(onPermissionChanged: _onPermissionGranted),
            SizedBox(
              height: MediaQuery.of(context).size.height * spaceConstant,
            ),
            if (AppConstants.useFamilyControls) ...[
              _buildProtectedAppsSection(),
              SizedBox(
                height: MediaQuery.of(context).size.height * spaceConstant,
              ),
            ],
            if (_lastReadChunk != null) ...[
              _buildLastReadCard(),
              SizedBox(
                height: MediaQuery.of(context).size.height * spaceConstant,
              ),
            ],
            _buildQuickActionsSection(),
            // const SizedBox(height: 5),
            // _buildRecentContentSection(),
            SizedBox(
              height: MediaQuery.of(context).size.height * spaceConstant,
            ),
            _buildFooterText(),
          ],
        ),
      ),
    );
  }

  /// Load the last read verse from the last ayah in the chunk displayed by overlay.
  /// This ensures the home screen shows the same verse as the overlay's last displayed ayah.
  /// Uses flutter.quran_last_displayed_index which is set by the overlay when displaying a chunk.
  Future<void> _loadLastReadVerse() async {
    // Use fresh data so we show same position as overlay/notification (reload native prefs first)
    // This reads flutter.quran_last_displayed_index which contains the 0-based index of ANY ayah in the chunk
    final lastRead = await StorageService.loadLastReadPositionFresh();
    if (kDebugMode) {
      print(
        '[HomeScreen] 🏠 _loadLastReadVerse: lastRead from storage: $lastRead',
      );
    }
    if (lastRead != null) {
      try {
        // 1. Fetch the entire chunk for the Reference Range (e.g. 2:4-5)
        final chunk = await DatabaseService().getChunk(
          lastRead['surah']!,
          lastRead['ayah']!,
        );

        // 2. Fetch the specific last ayah for the Text Display
        final verse = await DatabaseService().getAyah(
          lastRead['surah']!,
          lastRead['ayah']!,
        );

        if (mounted && chunk != null && verse != null) {
          if (kDebugMode) {
            print('[HomeScreen] 🏠 Loaded Chunk: ${chunk.reference}');
            print(
              '[HomeScreen] 🏠 Loaded Verse Text: ${verse.surahName}:${verse.ayaNumber}',
            );
          }
          setState(() {
            _lastReadChunk = chunk;
            _lastReadVerse = verse;
          });
        }
      } catch (e) {
        if (kDebugMode) {
          print('[HomeScreen] ❌ Error loading chunk/verse: $e');
        }
      }
    }
  }

  // Helper to convert English digits to Arabic numerals (local version or generic)
  String _toArabicDigits(int number) {
    const english = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

    String result = number.toString();
    for (int i = 0; i < 10; i++) {
      result = result.replaceAll(english[i], arabic[i]);
    }
    return result;
  }

  Widget _buildLastReadCard() {
    if (_lastReadChunk == null) return const SizedBox.shrink();

    return GestureDetector(
      onTap: _navigateToQuran,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppConstants.primaryGreen.withValues(alpha: 0.8),
              AppConstants.primaryGreen.withValues(alpha: 0.6),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppConstants.primaryGreen.withValues(alpha: 0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.menu_book_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  LocaleHelper.isArabic ? 'تابِع القراءة' : 'Continue Reading',
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    // Use simple "Name Ayah" format with Arabic digits
                    '${_lastReadVerse!.surahName} ${_toArabicDigits(_lastReadVerse!.ayaNumber)}',
                    style: TextStyle(
                      fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    textDirection: TextDirection.rtl,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: Text(
                // Show ONLY the last ayah's text, with Arabic numeral decoration
                '${_lastReadVerse!.text.replaceAll(RegExp(r'[\d]+$'), '')} \uFD3F${_toArabicDigits(_lastReadVerse!.ayaNumber)}\uFD3E',
                style: const TextStyle(
                  fontFamily: 'Amiri', // Quran font
                  fontSize: 22,
                  height: 1.8,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
                maxLines: 3, // Increased for chunks
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                icon: Icons.explore_rounded,
                title: 'Qibla',
                titleAr: 'القبلة',
                color: AppConstants.secondaryGold,
                onTap: () => _navigateTo(const QiblaScreen()),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildQuickActionCard(
                icon: Icons.touch_app_rounded,
                title: 'Sebha',
                titleAr: 'سبحة',
                color: AppConstants.primaryGreen,
                onTap: () => _navigateTo(const SebhaScreen()),
              ),
            ),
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
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProtectedAppsSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppConstants.backgroundMid.withValues(alpha: 0.5),
            AppConstants.backgroundMid.withValues(alpha: 0.3),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppConstants.primaryGreen.withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Foldable header
          GestureDetector(
            onTap: () => setState(() => _isAppsExpanded = !_isAppsExpanded),
            behavior: HitTestBehavior.opaque,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppConstants.primaryGreen.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.apps_rounded,
                    color: AppConstants.primaryGreen,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        LocaleHelper.isArabic
                            ? 'تطبيقات التذكير'
                            : 'Reminder Apps',
                        style: TextStyle(
                          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _blockedApps.isEmpty
                            ? (LocaleHelper.isArabic
                                  ? 'لا توجد تطبيقات'
                                  : 'No apps added')
                            : (LocaleHelper.isArabic
                                  ? '${_blockedApps.length} تطبيق'
                                  : '${_blockedApps.length} app${_blockedApps.length > 1 ? 's' : ''}'),
                        style: TextStyle(
                          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                          fontSize: 11,
                          color: Theme.of(context).textTheme.bodySmall?.color,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedRotation(
                  duration: const Duration(milliseconds: 100),
                  turns: _isAppsExpanded ? 0.5 : 0,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppConstants.overlayLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: Theme.of(context).textTheme.bodySmall?.color,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Animated collapsible content
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            crossFadeState: _isAppsExpanded
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            firstChild: Column(
              children: [
                const SizedBox(height: 16),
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
                const SizedBox(height: 12),
                _buildAddAppsButton(),
              ],
            ),
            secondChild: const SizedBox.shrink(),
          ),
        ],
      ),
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
                color: Theme.of(context).textTheme.bodySmall?.color,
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
            child: () {
              final cached = _appIconCache[app.packageName];
              if (cached != null) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.memory(cached.icon, fit: BoxFit.cover),
                );
              }
              return const Icon(
                Icons.apps_rounded,
                color: AppConstants.textSecondary,
                size: 28,
              );
            }(),
          ),
          const SizedBox(height: 8),
          Text(
            app.appName,
            style: TextStyle(
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
              fontSize: 11,
              color: Theme.of(context).textTheme.bodySmall?.color,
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
    final l10n = AppLocalizations.of(context);
    final tagline =
        l10n?.homeTagline ??
        'Building your spiritual fortress, one choice at a time';
    return Column(
      children: [
        Center(
          child: Text(
            tagline,
            style: TextStyle(
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
              fontSize: 12,
              color: Theme.of(
                context,
              ).textTheme.bodySmall?.color?.withValues(alpha: 0.5),
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 20),
        // DEBUG: Test Adhan Button
        if (kDebugMode)
          TextButton.icon(
            onPressed: () => PrayerService().testAdhan(),
            icon: const Icon(Icons.notifications_active, size: 16),
            label: const Text('Test Adhan'),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red.withValues(alpha: 0.5),
              textStyle: const TextStyle(fontSize: 12),
            ),
          ),
      ],
    );
  }

  Future<void> _navigateToQuran() async {
    // 1. Try to use the loaded chunk first (has accurate Page from DB)
    if (_lastReadChunk != null) {
      try {
        final rowId = _lastReadChunk!.ayahUQnumber;
        final pageNum = _lastReadChunk!.page;

        if (kDebugMode) {
          print(
            '[HomeScreen] 🚀 Navigating to Quran using _lastReadChunk: ID=$rowId Page=$pageNum',
          );
        }

        if (!mounted || pageNum == null || rowId == null) return;
        await Navigator.of(context).push(
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) =>
                SurahScreen(pageNumber: pageNum, ayahUQNum: rowId),
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
          ),
        );
        await _loadData();
        return;
      } catch (e) {
        if (kDebugMode) {
          print('[HomeScreen] ❌ Error navigating with _lastReadChunk: $e');
        }
      }
    }

    // 2. Fallback to Storage (unified with overlay/notification)
    final lastRead = await StorageService.loadLastReadPositionFresh();
    if (kDebugMode) {
      print('[HomeScreen] 🚀 Navigating to Quran fallback: lastRead=$lastRead');
    }

    if (lastRead != null) {
      try {
        final verse = await DatabaseService().getAyahByPage(
          lastRead['page']!,
          lastRead['ayah']!,
        );

        if (!mounted) return;

        final rowId = verse?.id;
        final page = verse?.page ?? lastRead['page']!;

        if (rowId != null) {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SurahScreen(pageNumber: page, ayahUQNum: rowId),
            ),
          );
          await _loadData();
          return;
        } else {
          print("rowId is null");
          // Fallback: If specific verse ID is missing, usage first verse of the page
          final pageVerses = await DatabaseService().getVersesForPage(page);

          if (!mounted) return;

          if (pageVerses.isNotEmpty && pageVerses.first.id != null) {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SurahScreen(
                  pageNumber: page,
                  ayahUQNum: pageVerses.first.id!,
                ),
              ),
            );
            await _loadData();
            return;
          }
        }
      } catch (e) {
        // Fallback to list if error
      }
    }

    // Default: Go to list
    _navigateTo(const QuranScreen());
  }

  Future<void> _onPermissionGranted() async {
    // 1. Fetch location
    final position = await LocationService().determinePosition();

    if (position != null) {
      // 2. Update settings
      var settings = StorageService.loadPrayerSettings();
      settings = settings.copyWith(
        latitude: position.latitude,
        longitude: position.longitude,
        enabled: true,
      );

      // 3. Save & Notify Helper
      await PrayerServiceHelper.updatePrayerSettings(settings);
    }

    // 4. Reload UI
    await _loadData();
  }

  void _navigateTo(Widget screen) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen))
        .then((_) => _loadData()); // Refresh on return
  }
}

class _PermissionStatusCard extends StatefulWidget {
  final VoidCallback? onPermissionChanged;

  const _PermissionStatusCard({this.onPermissionChanged});

  @override
  State<_PermissionStatusCard> createState() => _PermissionStatusCardState();
}

class _PermissionStatusCardState extends State<_PermissionStatusCard>
    with WidgetsBindingObserver {
  bool _usageGranted = false;
  bool _overlayGranted = false;
  bool _notificationGranted = false;

  bool _locationGranted = false;
  bool _batteryGranted = false;
  bool _showBatteryRow = false; // New flag for delayed display
  // bool _accessibilityGranted = false; // Removed as requested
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
      _usageGranted &&
      _overlayGranted &&
      _notificationGranted &&
      (_batteryGranted || !_showBatteryRow);
  // _accessibilityGranted;

  Future<void> _checkPermissions() async {
    // Check Notification
    final notificationStatus = await Permission.notification.status;
    // Android-only: overlay, usage, battery; on iOS skip to avoid crashes
    bool overlayGranted = true;
    bool usageGranted = true;
    bool batteryGranted = true;
    bool showBatteryRow = false;
    if (Platform.isAndroid) {
      final overlayStatus = await Permission.systemAlertWindow.status;
      overlayGranted = overlayStatus.isGranted;
      usageGranted = await AppMonitorService().hasUsageStatsPermission();
      final batteryStatus = await Permission.ignoreBatteryOptimizations.status;
      batteryGranted = batteryStatus.isGranted;
      showBatteryRow = StorageService.getAppLaunchCount() >= 2;
    }

    // Check Location
    final locationStatus = await Permission.location.status;

    setState(() {
      _notificationGranted = notificationStatus.isGranted;
      _overlayGranted = overlayGranted;
      _usageGranted = usageGranted;
      _locationGranted = locationStatus.isGranted;
      _batteryGranted = batteryGranted;
      _showBatteryRow = showBatteryRow;
      _isChecking = false;
    });

    if (mounted && _allPermissionsGranted) {
      widget.onPermissionChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Dependency on Localizations to force rebuild on language change
    Localizations.localeOf(context);

    // Hide widget if still checking or if all permissions are granted
    if (_isChecking || _allPermissionsGranted) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(top: 12),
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
          SizedBox(height: MediaQuery.of(context).size.height * 0.018),
          Text(
            LocaleHelper.isArabic
                ? 'الصلاحيات المطلوبة'
                : 'REQUIRED PERMISSIONS',
            style: const TextStyle(
              fontFamily:
                  'Inter', // Or Amiri if needed, but Inter handles Arabic reasonably well for bold headers usually, checking LocaleHelper usage elsewhere it switches font.
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppConstants.textSecondary,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 12),
          // Only show missing permissions with dividers between them
          ..._buildMissingPermissionRows(),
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
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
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
                  isGranted
                      ? (LocaleHelper.isArabic ? 'ممنوح' : 'GRANTED')
                      : (LocaleHelper.isArabic ? 'إصلاح' : 'FIX'),
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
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

  /// Builds a list of only missing permission rows with dividers between them
  List<Widget> _buildMissingPermissionRows() {
    final List<Widget> rows = [];

    void addRow({
      required IconData icon,
      required String label,
      required bool isGranted,
      required VoidCallback onTap,
    }) {
      if (!isGranted) {
        if (rows.isNotEmpty) {
          rows.add(const Divider(height: 16, color: Colors.white10));
        }
        rows.add(
          _buildPermissionRow(
            icon: icon,
            label: label,
            isGranted: isGranted,
            onTap: onTap,
          ),
        );
      }
    }

    // Usage Access (Android only)
    if (Platform.isAndroid) {
      addRow(
        icon: Icons.data_usage_rounded,
        label: LocaleHelper.isArabic ? 'إذن الوصول للاستخدام' : 'Usage Access',
        isGranted: _usageGranted,
        onTap: () => _openUsageAccessSettings(),
      );

      // Display Over Apps
      addRow(
        icon: Icons.layers_rounded,
        label: LocaleHelper.isArabic
            ? 'العرض فوق التطبيقات'
            : 'Display Over Apps',
        isGranted: _overlayGranted,
        onTap: () => _openOverlaySettings(),
      );
    }

    // Accessibility Service - REMOVED
    /*
    addRow(
      icon: Icons.accessibility_new_rounded,
      label: LocaleHelper.isArabic
          ? 'خدمة إمكانية الوصول'
          : 'Accessibility Service',
      isGranted: _accessibilityGranted,
      onTap: () => _showAccessibilityDisclosure(),
    );
    */

    // Notifications
    addRow(
      icon: Icons.notifications_active_rounded,
      label: LocaleHelper.isArabic ? 'الإشعارات' : 'Notifications',
      isGranted: _notificationGranted,
      onTap: () async {
        final status = await Permission.notification.status;
        if (status.isPermanentlyDenied) {
          await openAppSettings();
        } else {
          await Permission.notification.request();
        }
        await _checkPermissions();
        if (await Permission.notification.status.isGranted) {
          widget.onPermissionChanged?.call();
        }
      },
    );

    // Location
    addRow(
      icon: Icons.location_on_rounded,
      label: LocaleHelper.isArabic ? 'الموقع' : 'Location',
      isGranted: _locationGranted,
      onTap: () async {
        final status = await Permission.location.status;
        if (status.isPermanentlyDenied) {
          await openAppSettings();
        } else {
          await Permission.location.request();
        }
        await _checkPermissions();
        if (await Permission.location.status.isGranted) {
          widget.onPermissionChanged?.call();
        }
      },
    );

    // Battery Optimization (Android only)
    if (Platform.isAndroid && _showBatteryRow) {
      addRow(
        icon: Icons.battery_alert_rounded,
        label: LocaleHelper.isArabic
            ? 'تحسين البطارية (مهم)'
            : 'Battery Optimization',
        isGranted: _batteryGranted,
        onTap: () async {
          final status = await Permission.ignoreBatteryOptimizations.status;
          if (status.isDenied) {
            await Permission.ignoreBatteryOptimizations.request();
          }
          await _checkPermissions();
          if (await Permission.ignoreBatteryOptimizations.status.isGranted) {
            widget.onPermissionChanged?.call();
          }
        },
      );
    }

    return rows;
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
