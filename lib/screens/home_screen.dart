// lib/screens/home_screen.dart
// Main dashboard screen showing stats, protected apps, and quick actions

import 'dart:async';
import 'dart:io' show Platform;
import '../utils/error_handler.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

import '../repositories/quran_index_repository.dart';
import '../providers/app_state_providers.dart';
import '../widgets/review_request_dialog.dart';
import '../services/permission_request_queue.dart';

/// HomeScreen is the main dashboard of the app.
/// T058: UI updates on progress change are silent (no toast/animation).
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver, RouteAware {
  static const MethodChannel _statsChannel = MethodChannel(
    'com.ahmed.app/stats',
  );

  // ignore: unused_field
  UserStatistics _stats = UserStatistics.initial();
  List<BlockedApp> _blockedApps = [];
  // ignore: unused_field
  // ignore: unused_field
  bool _isLoading = true;
  bool _isAppsExpanded = false; // Track foldable state for apps section
  double spaceConstant = 0.018;
  LastReadCardData? _lastGoodLastReadCard;
  // Cache for app icons to prevent repeated fetching
  final Map<String, ApplicationWithIcon> _appIconCache = {};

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
    // 008-app-review-popup: show review dialog after main screen visible with delay
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        Future.delayed(const Duration(seconds: 2), () {
          if (!mounted) return;
          if (StorageService.shouldShowReviewPrompt()) {
            showReviewRequestDialog(context);
          }
        }),
      );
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
                  await PermissionRequestQueue.request(
                    Permission.ignoreBatteryOptimizations,
                  );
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
  /// Also re-checks review prompt so it can show when user returns and count reached threshold.
  @override
  void didPopNext() {
    _setupStatsListener();
    ref.invalidate(lastReadCardProvider);
    // 008-app-review-popup: when returning to home, show review dialog if eligible (e.g. count hit 4 while on another screen)
    unawaited(
      Future.delayed(const Duration(seconds: 1), () {
        if (!mounted) return;
        if (StorageService.shouldShowReviewPrompt()) {
          showReviewRequestDialog(context);
        }
      }),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Reload data when app returns to foreground (after user dismissed overlay)
    if (state == AppLifecycleState.resumed) {
      // Always refresh the Continue Reading card; keep heavy loads throttled.
      ref.invalidate(lastReadCardProvider);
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
        // Refresh only the last read card immediately (no throttle)
        if (mounted) {
          ref.invalidate(lastReadCardProvider);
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

    // Last read card is loaded via Riverpod (lastReadCardProvider)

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
    HijriCalendar.setLocal(LocaleHelper.isArabic ? 'ar' : 'en');
    final hijriDate = HijriCalendar.now();

    return AppBar(
      backgroundColor: theme.appBarTheme.backgroundColor,
      elevation: 0,
      automaticallyImplyLeading: false,
      title: Row(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Tooltip(
              message: LocaleHelper.isArabic ? 'دعم' : 'Support',
              child: InkWell(
                onTap: () => showReviewRequestDialog(context),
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
                        LocaleHelper.isArabic ? 'دعم' : 'Support',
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
            LocaleHelper.localizeDigits(hijriDate.toFormat('dd MMMM')),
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
        // IconButton(
        //   icon: const Icon(Icons.bar_chart_sharp),
        //   color: theme.textTheme.bodySmall?.color,
        //   onPressed: () => _navigateTo(const StatisticsScreen()),
        // ),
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
            Consumer(
              builder: (context, ref, _) {
                final lastReadAsync = ref.watch(lastReadCardProvider);

                Widget cardFor(LastReadCardData? d) {
                  if (d == null || d.chunk == null || d.verse == null) {
                    return const SizedBox.shrink();
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLastReadCard(chunk: d.chunk!, verse: d.verse!),
                      SizedBox(
                        height:
                            MediaQuery.of(context).size.height * spaceConstant,
                      ),
                    ],
                  );
                }

                return lastReadAsync.when(
                  data: (data) {
                    final valid = data.chunk != null && data.verse != null;
                    if (valid) _lastGoodLastReadCard = data;
                    return cardFor(valid ? data : _lastGoodLastReadCard);
                  },
                  loading: () => cardFor(_lastGoodLastReadCard),
                  error: (_, _) => cardFor(_lastGoodLastReadCard),
                );
              },
            ),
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

  Widget _buildLastReadCard({
    required ContentItem chunk,
    required QuranVerse verse,
  }) {
    return GestureDetector(
      onTap: () => _navigateToQuran(chunk: chunk),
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
                    // Chunk reference (e.g. "Al-Baqarah 10-12") or fallback to verse
                    chunk.reference.isNotEmpty
                        ? chunk.reference
                        : '${verse.surahName} ${_toArabicDigits(verse.ayaNumber)}',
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
                '${verse.text.replaceAll(RegExp(r'[\d]+$'), '')} \uFD3F${_toArabicDigits(verse.ayaNumber)}\uFD3E',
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
                                  ? LocaleHelper.localizeDigits(
                                      '${_blockedApps.length} تطبيق',
                                    )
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
        onPressed: () async {
          bool allGranted =
              await Permission.notification.status.isGranted &&
              await Permission.location.status.isGranted;
          if (Platform.isAndroid) {
            final overlayGranted =
                await Permission.systemAlertWindow.status.isGranted;
            final usageGranted = await AppMonitorService()
                .hasUsageStatsPermission();
            final batteryGranted =
                await Permission.ignoreBatteryOptimizations.status.isGranted;
            final showBatteryRow = StorageService.getAppLaunchCount() >= 2;
            allGranted =
                allGranted &&
                overlayGranted &&
                usageGranted &&
                (batteryGranted || !showBatteryRow);
          }

          if (mounted) {
            if (!allGranted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    LocaleHelper.isArabic
                        ? 'يرجى إكمال الصلاحيات المطلوبة أولاً'
                        : 'Please complete the required permissions first',
                    style: TextStyle(
                      fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    ),
                  ),
                  backgroundColor: AppConstants.error,
                ),
              );
              return;
            }
            _navigateTo(const AppSelectionScreen());
          }
        },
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

  Future<void> _navigateToQuran({ContentItem? chunk}) async {
    // 1. Try to use the loaded chunk first (has accurate Page from DB)
    if (chunk != null) {
      try {
        final rowId = chunk.ayahUQnumber;
        final pageNum = chunk.page;

        if (kDebugMode) {
          print(
            '[HomeScreen] 🚀 Navigating to Quran using chunk: ID=$rowId Page=$pageNum',
          );
        }

        if (!mounted || pageNum == null || rowId == null) return;
        await Navigator.of(context).push(
          _buildInstantRoute(
            SurahScreen(pageNumber: pageNum, ayahUQNum: rowId),
          ),
        );
        ref.invalidate(lastReadCardProvider);
        return;
      } catch (e) {
        ErrorHandler.logError(
          '[HomeScreen] ❌ Error navigating with chunk: $e',
          error: e,
        );
      }
    }

    // 2. Fallback to Storage (unified with overlay/notification)
    final lastRead = await StorageService.loadLastReadPositionFresh();
    if (kDebugMode) {
      print('[HomeScreen] 🚀 Navigating to Quran fallback: lastRead=$lastRead');
    }

    if (lastRead != null) {
      try {
        final verse = await QuranIndexRepository().getAyahByPage(
          lastRead['page']!,
          lastRead['ayah']!,
        );

        if (!mounted) return;

        final rowId = verse?.id;
        final page = verse?.page ?? lastRead['page']!;

        if (rowId != null) {
          await Navigator.of(context).push(
            _buildInstantRoute(SurahScreen(pageNumber: page, ayahUQNum: rowId)),
          );
          ref.invalidate(lastReadCardProvider);
          return;
        } else {
          print("rowId is null");
          // Fallback: If specific verse ID is missing, usage first verse of the page
          final pageVerses = await QuranIndexRepository().getVersesForPage(
            page,
          );

          if (!mounted) return;

          if (pageVerses.isNotEmpty && pageVerses.first.id != null) {
            await Navigator.of(context).push(
              _buildInstantRoute(
                SurahScreen(pageNumber: page, ayahUQNum: pageVerses.first.id!),
              ),
            );
            ref.invalidate(lastReadCardProvider);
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
    try {
      final position = await LocationService().determinePosition();

      // 2. Update settings
      var settings = StorageService.loadPrayerSettings();
      settings = settings.copyWith(
        latitude: position.latitude,
        longitude: position.longitude,
        enabled: true,
      );

      // 3. Save & Notify Helper
      await PrayerServiceHelper.updatePrayerSettings(settings);
    } catch (_) {
      // LocationService now throws on failure — fall through to reload UI
    }

    // 4. Reload UI
    await _loadData();
  }

  Route<void> _buildInstantRoute(Widget screen) {
    return PageRouteBuilder<void>(
      pageBuilder: (context, animation, secondaryAnimation) => screen,
      maintainState: false,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );
  }

  void _navigateTo(Widget screen) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen))
        .then((_) => _loadData()); // Refresh on return
  }
}

/// T054: Permission status card shown when permissions are missing.
/// User can grant missing permissions later from home screen.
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
  bool _allGrantedCallbackSent = false;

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

    if (!mounted) return;

    setState(() {
      _notificationGranted = notificationStatus.isGranted;
      _overlayGranted = overlayGranted;
      _usageGranted = usageGranted;
      _locationGranted = locationStatus.isGranted;
      _batteryGranted = batteryGranted;
      _showBatteryRow = showBatteryRow;
      _isChecking = false;
    });

    if (_allPermissionsGranted) {
      // Avoid repeating expensive "all granted" side-effects on every resume.
      if (!_allGrantedCallbackSent) {
        _allGrantedCallbackSent = true;
        widget.onPermissionChanged?.call();
      }
    } else {
      _allGrantedCallbackSent = false;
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
          await PermissionRequestQueue.request(Permission.notification);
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
          await PermissionRequestQueue.request(Permission.location);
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
            await PermissionRequestQueue.request(
              Permission.ignoreBatteryOptimizations,
            );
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
