// lib/screens/app_selection_screen.dart
// Screen for selecting apps to protect

import 'package:device_apps/device_apps.dart';
import 'package:flutter/material.dart';
import 'dart:io';
import '../services/services.dart';
import '../services/analytics_service.dart';
import 'package:flutter/services.dart';
import 'home_screen.dart';
import '../utils/error_handler.dart';

import '../utils/constants.dart';
import '../models/blocked_app.dart';
import '../utils/locale_helper.dart';
import '../l10n/generated/app_localizations.dart';
import '../widgets/app_icon.dart';

/// AppSelectionScreen allows users to select apps to protect.
class AppSelectionScreen extends StatefulWidget {
  final bool isOnboarding;

  const AppSelectionScreen({super.key, this.isOnboarding = false});

  @override
  State<AppSelectionScreen> createState() => _AppSelectionScreenState();
}

class _AppSelectionScreenState extends State<AppSelectionScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<AppInfo> _allApps = [];
  List<AppInfo> _filteredApps = [];
  Set<String> _selectedPackages = {};
  bool _isLoading = true;
  bool _hasChanges = false;

  // static const int _maxFreeApps = 3;

  @override
  void initState() {
    super.initState();
    _loadApps();
  }

  Future<void> _loadApps() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    // Load already blocked apps
    final blockedApps = StorageService.loadBlockedApps();
    final selectedPackages = blockedApps.map((a) => a.packageName).toSet();
    var allApps = <AppInfo>[];

    // Load real installed apps
    if (!Platform.isIOS) {
      try {
        final apps = await AppMonitorService().getInstalledApps();

        allApps = apps.map((app) {
          // Icons load per package as rows build. Fetching them for every
          // installed app up front produced a single oversized platform-channel
          // message that could OOM in StandardMessageCodec.writeBytes.
          final Widget iconWidget = AppIcon(packageName: app.packageName);

          // Determine category (simplified)
          String category = 'Other';
          if (app.category == ApplicationCategory.social) {
            category = 'Social';
          } else if (app.category == ApplicationCategory.game) {
            category = 'Games';
          } else if (app.category == ApplicationCategory.video) {
            category = 'Video';
          } else if (app.category == ApplicationCategory.audio) {
            category = 'Music';
          }

          return AppInfo(app.appName, app.packageName, iconWidget, category);
        }).toList();

        // Sort: high-priority social apps first, then other apps
        allApps.sort((a, b) {
          final aSelected = selectedPackages.contains(a.packageName);
          final bSelected = selectedPackages.contains(b.packageName);
          final aIsSocial = _isSocialApp(a);
          final bIsSocial = _isSocialApp(b);
          final aIsHighPriority = _isHighPrioritySocialApp(a);
          final bIsHighPriority = _isHighPrioritySocialApp(b);

          // Calculate priority: higher = appears first
          // Priority levels:
          // 6: Selected high-priority social (WhatsApp, TikTok, Instagram, Messenger - selected)
          // 5: Non-selected high-priority social (WhatsApp, TikTok, Instagram, Messenger - not selected)
          // 4: Selected other social
          // 3: Selected non-social
          // 2: Non-selected other social
          // 1: Non-selected non-social
          int getPriority(bool selected, bool social, bool highPriority) {
            if (highPriority && selected) return 6;
            if (highPriority && !selected) return 5;
            if (selected && social) return 4;
            if (selected && !social) return 3;
            if (!selected && social) return 2;
            return 1; // !selected && !social
          }

          final aPriority = getPriority(aSelected, aIsSocial, aIsHighPriority);
          final bPriority = getPriority(bSelected, bIsSocial, bIsHighPriority);

          // Compare by priority first
          if (aPriority != bPriority) {
            return bPriority.compareTo(aPriority); // Higher priority first
          }

          // Same priority: sort alphabetically
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
      } catch (e, stackTrace) {
        ErrorHandler.logError(
          'Error loading apps: $e',
          error: e,
          stackTrace: stackTrace,
        );
        // Fallback or show error? For now, empty list is fine as we handle empty state
      }
    } // End platform check

    if (!mounted) return;
    setState(() {
      _selectedPackages = selectedPackages;
      _allApps = allApps;
      _filteredApps = allApps;
      _isLoading = false;
    });
  }

  bool _isHighPrioritySocialApp(AppInfo app) {
    // High-priority social media apps that should always appear at the top
    const highPriorityKeywords = [
      'whatsapp',
      'tiktok',
      'instagram',
      'messenger',
    ];

    final packageLower = app.packageName.toLowerCase();
    final nameLower = app.name.toLowerCase();

    for (final keyword in highPriorityKeywords) {
      if (packageLower.contains(keyword) || nameLower.contains(keyword)) {
        return true;
      }
    }

    return false;
  }

  bool _isSocialApp(AppInfo app) {
    // Exclude productivity apps that Android incorrectly categorizes as social
    const excludedPackages = [
      'com.android.chrome',
      'com.google.android.gm', // Gmail
      'com.google.android.contacts',
      'com.google.android.apps.messaging', // Messages
      'com.google.android.apps.tachyon', // Meet (could be social, but more productivity)
    ];

    if (excludedPackages.contains(app.packageName)) {
      return false;
    }

    // Common social media app package identifiers
    // Using broader keywords to catch different package naming patterns
    const socialKeywords = [
      'facebook',
      'instagram',
      'twitter',
      'tiktok',
      'zhiliaoapp', // TikTok
      'snapchat',
      'youtube',
      'whatsapp',
      'telegram',
      'pinterest',
      'linkedin',
      'reddit',
      'discord',
      'messenger',
      'meta',
      'vanced',
      'newpipe',
      'skype',
      'viber',
      'wechat',
      'kik',
      'tumblr',
      'badoo',
      'meetme',
      'tagged',
      'twitch',
    ];

    // Check package name (case-insensitive)
    final packageLower = app.packageName.toLowerCase();
    final nameLower = app.name.toLowerCase();

    for (final keyword in socialKeywords) {
      if (packageLower.contains(keyword) || nameLower.contains(keyword)) {
        return true;
      }
    }

    // Check category
    if (app.category == 'Social') {
      return true;
    }

    return false;
  }

  // _getSampleApps removed

  void _filterApps(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredApps = _allApps;
      } else {
        _filteredApps = _allApps
            .where(
              (app) =>
                  app.name.toLowerCase().contains(query.toLowerCase()) ||
                  app.category.toLowerCase().contains(query.toLowerCase()),
            )
            .toList();

        // Re-apply sorting to filtered results
        _filteredApps.sort((a, b) {
          final aSelected = _selectedPackages.contains(a.packageName);
          final bSelected = _selectedPackages.contains(b.packageName);
          final aIsSocial = _isSocialApp(a);
          final bIsSocial = _isSocialApp(b);
          final aIsHighPriority = _isHighPrioritySocialApp(a);
          final bIsHighPriority = _isHighPrioritySocialApp(b);

          // Calculate priority: higher = appears first
          int getPriority(bool selected, bool social, bool highPriority) {
            if (highPriority && selected) return 6;
            if (highPriority && !selected) return 5;
            if (selected && social) return 4;
            if (selected && !social) return 3;
            if (!selected && social) return 2;
            return 1; // !selected && !social
          }

          final aPriority = getPriority(aSelected, aIsSocial, aIsHighPriority);
          final bPriority = getPriority(bSelected, bIsSocial, bIsHighPriority);

          // Compare by priority first
          if (aPriority != bPriority) {
            return bPriority.compareTo(aPriority); // Higher priority first
          }

          // Same priority: sort alphabetically
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
      }
    });
  }

  void _toggleApp(String packageName) {
    if (_selectedPackages.contains(packageName)) {
      setState(() {
        _selectedPackages.remove(packageName);
        _hasChanges = true;
      });
    } else {
      // if (_selectedPackages.length >= _maxFreeApps) {
      //   _showLimitDialog();
      //   return;
      // }
      setState(() {
        _selectedPackages.add(packageName);
        _hasChanges = true;
      });
    }
  }

  // void _showLimitDialog() {
  //   showDialog(
  //     context: context,
  //     builder: (context) => AlertDialog(
  //       backgroundColor: AppConstants.backgroundDark,
  //       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
  //       title: Text(
  //         LocaleHelper.isArabic
  //             ? '🔒 حد الباقة المجانية'
  //             : '🔒 Free Tier Limit',
  //         style: const TextStyle(color: AppConstants.textPrimary),
  //       ),
  //       content: Text(
  //         LocaleHelper.isArabic
  //             ? 'تسمح الباقة المجانية بحماية ما يصل إلى 3 تطبيقات.\n\nقم بالترقية للباقة المميزة لحماية غير محدودة!'
  //             : 'Free tier allows protecting up to 3 apps.\n\nUpgrade to Premium for unlimited app protection!',
  //         style: TextStyle(
  //           fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
  //           color: AppConstants.textSecondary,
  //         ),
  //       ),
  //       actions: [
  //         TextButton(
  //           onPressed: () => Navigator.pop(context),
  //           child: const Text('OK'),
  //         ),
  //         ElevatedButton(
  //           onPressed: () {
  //             Navigator.pop(context);
  //           },
  //           style: ElevatedButton.styleFrom(
  //             backgroundColor: AppConstants.secondaryGold,
  //             foregroundColor: Colors.black,
  //           ),
  //           child: const Text('Upgrade'),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  bool get _allInScopeSelected {
    final inScope = _searchController.text.isNotEmpty
        ? _filteredApps
        : _allApps;
    if (inScope.isEmpty) return false;
    return inScope.every((app) => _selectedPackages.contains(app.packageName));
  }

  void _toggleSelectAll() {
    final inScope = _searchController.text.isNotEmpty
        ? _filteredApps
        : _allApps;
    setState(() {
      if (_allInScopeSelected) {
        for (final app in inScope) {
          _selectedPackages.remove(app.packageName);
        }
      } else {
        for (final app in inScope) {
          _selectedPackages.add(app.packageName);
        }
      }
      _hasChanges = true;
    });
  }

  // Sentinel returned by the iOS picker when tokens are saved but bundle IDs
  // cannot be extracted due to Apple's privacy model.
  static const _kIOSScreenTimeSentinel = '__screen_time__';

  Future<void> _saveAndPop() async {
    // On iOS the picker may return a sentinel instead of real bundle IDs.
    // The actual FamilyActivitySelection is already saved natively; we store
    // an empty Flutter-side list so no fake data pollutes StorageService.
    final isIOSScreenTimeSelection =
        Platform.isIOS && _selectedPackages.contains(_kIOSScreenTimeSentinel);

    // Convert selected packages to BlockedApp objects (skip sentinel)
    final realPackages = isIOSScreenTimeSelection
        ? <String>{}
        : _selectedPackages;
    final blockedApps = realPackages.map((pkg) {
      final appInfo = _allApps.firstWhere(
        (a) => a.packageName == pkg,
        orElse: () => AppInfo('Unknown', pkg, const Text('📱'), 'Other'),
      );
      return BlockedApp(
        packageName: pkg,
        appName: appInfo.name,
        addedDate: DateTime.now(),
      );
    }).toList();

    await StorageService.saveBlockedApps(blockedApps);

    // Log analytics
    AnalyticsService().logAppsSaved(
      isIOSScreenTimeSelection ? 1 : _selectedPackages.length,
    );

    // Update the AppMonitorService singleton so it knows about the new apps
    // This will triggers startMonitoring() if needed
    AppMonitorService().updateBlockedApps(blockedApps);

    // CRITICAL: Sync to native SharedPreferences for AccessibilityService
    await StorageService.saveBlockedAppsListForNative(realPackages.toList());
    print(
      '[AppSelectionScreen] Synced ${_selectedPackages.length} apps to native',
    );

    // iOS: Always call applyShields — even with an empty list — so that any
    // previously active DeviceActivityMonitoring and shield state is cleared
    // when the user deselects all apps.
    final iosShieldPayload = isIOSScreenTimeSelection
        ? [_kIOSScreenTimeSentinel]
        : realPackages.toList();
    if (Platform.isIOS) {
      try {
        final result = await AppMonitorService().applyShields(iosShieldPayload);
        if (!mounted) return;
        if (iosShieldPayload.isNotEmpty &&
            result != null &&
            result['status'] == 'partial') {
          final missing =
              (result['missing'] as List?)?.cast<dynamic>() ?? const [];
          final missingCount = missing.length;
          final msg = LocaleHelper.isArabic
              ? 'تم تفعيل الحماية جزئياً. تعذر تفعيل $missingCount تطبيق. أعد اختيار التطبيقات من Screen Time.'
              : 'Protection applied partially. $missingCount app(s) could not be activated. Please re-select apps in Screen Time.';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(msg),
              backgroundColor: Colors.orange.shade700,
            ),
          );
        }
      } on PlatformException catch (e) {
        if (!mounted) return;
        // Only show errors when apps were actually selected; an empty-list
        // clear should never throw but guard just in case.
        if (iosShieldPayload.isNotEmpty) {
          String errorMessage = LocaleHelper.isArabic
              ? 'حدث خطأ أثناء تفعيل الحماية'
              : 'Error activating protection';

          if (e.code == 'NO_SELECTION') {
            errorMessage = LocaleHelper.isArabic
                ? 'لا يوجد اختيار محفوظ من Screen Time. أعد اختيار التطبيقات ثم احفظ.'
                : 'No saved Screen Time selection found. Please re-select apps and save.';
          } else if (e.code == 'MAPPING_FAILED') {
            final details = e.details;
            final missingCount = details is Map && details['missing'] is List
                ? (details['missing'] as List).length
                : null;
            errorMessage = LocaleHelper.isArabic
                ? 'تعذر ربط بعض التطبيقات المحددة (${missingCount ?? 0}). أعد اختيار التطبيقات من Screen Time ثم احفظ.'
                : 'Some selected apps could not be mapped (${missingCount ?? 0}). Re-select apps in Screen Time and save again.';
          }

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMessage),
              backgroundColor: AppConstants.error,
            ),
          );
          return;
        }
      }
    }

    // Check permissions and warn if missing
    if (mounted && _selectedPackages.isNotEmpty && !Platform.isIOS) {
      final hasUsage = await AppMonitorService().hasUsageStatsPermission();
      final hasOverlay = await AppMonitorService().canDrawOverlays();

      if (!hasUsage || !hasOverlay) {
        if (!mounted) return;
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: AppConstants.backgroundDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              LocaleHelper.isArabic
                  ? '⚠️ أذونات مفقودة'
                  : '⚠️ Missing Permissions',
              style: const TextStyle(color: AppConstants.error),
            ),
            content: Text(
              LocaleHelper.isArabic
                  ? 'لكي تعمل الحماية، يحتاج حصن إلى إذن "الوصول للاستخدام" و "الظهور فوق التطبيقات". يرجى منح هذه الأذونات في الشاشة الرئيسية.'
                  : 'For protection to work, Hisn needs "Usage Access" and "Display Over Apps" permissions. Please grant them on the Home Screen.',
              style: const TextStyle(color: AppConstants.textPrimary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  LocaleHelper.isArabic ? 'حسناً' : 'OK',
                  style: const TextStyle(color: AppConstants.primaryGreen),
                ),
              ),
            ],
          ),
        );
      }
    }

    if (!mounted) return;

    if (widget.isOnboarding) {
      // Complete onboarding and go to Home
      await StorageService.setOnboardingComplete(true);
      if (!mounted) return;
      await Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      appBar: AppBar(
        backgroundColor: AppConstants.backgroundDark,
        elevation: 0,
        leading: widget.isOnboarding
            ? null // No back button during onboarding flow (optional, but cleaner)
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).pop(),
              ),
        automaticallyImplyLeading: !widget.isOnboarding,
        title: Text(
          widget.isOnboarding
              ? (LocaleHelper.isArabic ? 'حماية التطبيقات' : 'Protect Apps')
              : (LocaleHelper.isArabic ? 'اختر التطبيقات' : 'Choose Apps'),
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          if (!Platform.isIOS)
            Builder(
              builder: (context) {
                final l10n = AppLocalizations.of(context);
                final canToggle = !_isLoading && _filteredApps.isNotEmpty;
                return TextButton(
                  onPressed: canToggle ? _toggleSelectAll : null,
                  child: Text(
                    _allInScopeSelected
                        ? (l10n?.appSelectionDeselectAll ?? 'Deselect all')
                        : (l10n?.appSelectionSelectAll ?? 'Select all'),
                    style: TextStyle(
                      fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                      color: canToggle
                          ? AppConstants.primaryGreen
                          : AppConstants.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              },
            ),
          if (!widget.isOnboarding && _hasChanges)
            TextButton(
              onPressed: _saveAndPop,
              child: Text(
                LocaleHelper.isArabic ? 'حفظ' : 'Save',
                style: TextStyle(
                  fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                  color: AppConstants.primaryGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),

      body: _isLoading
          ? _buildLoadingState()
          : (Platform.isIOS ? _buildIOSBody() : _buildBody()),
      floatingActionButton: widget.isOnboarding
          ? FloatingActionButton.extended(
              onPressed: _saveAndPop,
              backgroundColor: AppConstants.primaryGreen,
              label: Text(
                _selectedPackages.isEmpty
                    ? (LocaleHelper.isArabic ? 'تخطي' : 'Skip')
                    : (LocaleHelper.isArabic
                          ? 'إكمال الإعداد'
                          : 'Complete Setup'),
                style: TextStyle(
                  fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                  fontWeight: FontWeight.w600,
                ),
              ),
              icon: Icon(
                _selectedPackages.isEmpty ? Icons.skip_next : Icons.check,
              ),
            )
          : null,
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: CircularProgressIndicator(color: AppConstants.primaryGreen),
    );
  }

  Widget _buildBody() {
    return Column(
      children: [
        // Search bar
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _searchController,
            onChanged: _filterApps,
            style: const TextStyle(color: AppConstants.textPrimary),
            decoration: InputDecoration(
              hintText: LocaleHelper.isArabic
                  ? 'بحث في التطبيقات...'
                  : 'Search apps...',
              hintStyle: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                color: AppConstants.textSecondary,
              ),
              prefixIcon: const Icon(
                Icons.search,
                color: AppConstants.textSecondary,
              ),
              filled: true,
              fillColor: AppConstants.overlayLight,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),

        // Info banner
        // Container(
        //   margin: const EdgeInsets.symmetric(horizontal: 16),
        //   padding: const EdgeInsets.all(12),
        //   decoration: BoxDecoration(
        //     color: AppConstants.primaryGreen.withValues(alpha: 0.1),
        //     borderRadius: BorderRadius.circular(12),
        //     border: Border.all(
        //       color: AppConstants.primaryGreen.withValues(alpha: 0.3),
        //     ),
        //   ),
        //   child: Row(
        //     children: [
        //       const Icon(
        //         Icons.info_outline,
        //         color: AppConstants.primaryGreen,
        //         size: 20,
        //       ),
        //       const SizedBox(width: 12),
        //       Expanded(
        //         child: Text(
        //           LocaleHelper.isArabic
        //               ? 'الباقة المجانية: ${_selectedPackages.length}/$_maxFreeApps تطبيقات محددة'
        //               : 'Free tier: ${_selectedPackages.length}/$_maxFreeApps apps selected',
        //           style: TextStyle(
        //             fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
        //             fontSize: 13,
        //             color: AppConstants.primaryGreen,
        //           ),
        //         ),
        //       ),
        //     ],
        //   ),
        // ),
        const SizedBox(height: 16),

        // Apps grid
        Expanded(
          child: _filteredApps.isEmpty
              ? _buildEmptyState()
              : GridView.builder(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    MediaQuery.of(context).padding.bottom + 16,
                  ),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.85,
                  ),
                  itemCount: _filteredApps.length,
                  itemBuilder: (context, index) {
                    final app = _filteredApps[index];
                    final isSelected = _selectedPackages.contains(
                      app.packageName,
                    );
                    return _buildAppItem(app, isSelected);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off,
            size: 64,
            color: AppConstants.textSecondary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            LocaleHelper.isArabic ? 'لا توجد تطبيقات' : 'No apps found',
            style: TextStyle(
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
              fontSize: 16,
              color: AppConstants.textSecondary.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppItem(AppInfo app, bool isSelected) {
    return GestureDetector(
      onTap: () => _toggleApp(app.packageName),
      child: AnimatedContainer(
        duration: AppConstants.animationFast,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isSelected
              ? AppConstants.primaryGreen.withValues(alpha: 0.2)
              : AppConstants.overlayLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppConstants.primaryGreen : Colors.transparent,
            width: 2,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppConstants.primaryGreen.withValues(alpha: 0.3),
                    blurRadius: 12,
                    spreadRadius: 0,
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // App icon
            Stack(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: AppConstants.overlayMedium,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(child: app.icon),
                ),
                if (isSelected)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(
                        color: AppConstants.primaryGreen,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check,
                        size: 12,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            // App name
            Text(
              app.name,
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                fontSize: 11,
                color: isSelected
                    ? AppConstants.textPrimary
                    : AppConstants.textSecondary,
                fontWeight: isSelected ? FontWeight.w600 : null,
              ),
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIOSBody() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.security,
              size: 80,
              color: AppConstants.primaryGreen,
            ),
            const SizedBox(height: 24),
            Text(
              LocaleHelper.isArabic
                  ? 'حماية تطبيقات iOS'
                  : 'iOS Usage Protection',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppConstants.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              LocaleHelper.isArabic
                  ? 'اختر التطبيقات التي تريد حمايتها باستخدام ميزة Screen Time من Apple. سيتم حجب هذه التطبيقات حتى تقرأ الآية المجدولة.'
                  : 'Select apps to protect using Apple\'s Screen Time. These apps will be shielded until you read the scheduled Ayah.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                color: AppConstants.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 48),
            // Selected count
            Text(
              _selectedPackages.contains('__screen_time__')
                  ? (LocaleHelper.isArabic
                        ? 'تم حفظ الاختيار عبر Screen Time ✓'
                        : 'Selection saved via Screen Time ✓')
                  : (LocaleHelper.isArabic
                        ? 'تم اختيار ${_selectedPackages.length} تطبيق'
                        : '${_selectedPackages.length} apps selected'),
              style: const TextStyle(
                color: AppConstants.primaryGreen,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _openIOSPicker,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.primaryGreen,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  LocaleHelper.isArabic
                      ? 'اختيار التطبيقات'
                      : 'Select Apps via Screen Time',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openIOSPicker() async {
    setState(() => _isLoading = true);

    // 1. Check Authority
    final status = await AppMonitorService()
        .checkScreenTimeAuthorizationStatus();

    if (status == 'denied') {
      setState(() => _isLoading = false);
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: AppConstants.backgroundDark,
          title: Text(
            LocaleHelper.isArabic ? 'الإذن مطلوب' : 'Permission Required',
            style: const TextStyle(color: AppConstants.textPrimary),
          ),
          content: Text(
            LocaleHelper.isArabic
                ? 'يرجى تفعيل "قيود المحتوى والخصوصية" في إعدادات "مدة استخدام الجهاز" للسماح بحماية التطبيقات.'
                : 'Please enable "Content & Privacy Restrictions" in Screen Time settings to allow app protection.',
            style: const TextStyle(color: AppConstants.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                LocaleHelper.isArabic ? 'حسناً' : 'OK',
                style: const TextStyle(color: AppConstants.primaryGreen),
              ),
            ),
          ],
        ),
      );
      return;
    }

    // 2. Request if needed
    if (status == 'notDetermined') {
      final authorized = await AppMonitorService()
          .requestScreenTimeAuthorization();
      if (!authorized) {
        setState(() => _isLoading = false);
        return;
      }
    }

    // 3. Present Picker
    try {
      final selected = await AppMonitorService().presentAppPicker();
      if (mounted) {
        setState(() {
          // The native side returns ["__screen_time__"] when the user made a
          // selection but Apple's privacy model prevents extracting bundle IDs.
          // We store the sentinel so _saveAndPop knows to use the saved tokens.
          _selectedPackages = selected.toSet();
          _hasChanges = true;
        });
      }
    } on PlatformException catch (e) {
      if (!mounted) return;

      String? errorMessage;
      if (e.code == 'NO_SELECTION') {
        errorMessage = LocaleHelper.isArabic
            ? 'يرجى اختيار تطبيق واحد على الأقل'
            : 'Please select at least one app';
      } else if (e.code == 'PRIVACY_RESTRICTION') {
        errorMessage = LocaleHelper.isArabic
            ? 'تعذر الوصول لمعلومات التطبيقات بسبب قيود الخصوصية'
            : 'Unable to access app information due to privacy settings';
      } else if (e.code != 'CANCELLED') {
        // Assuming cancelled doesn't throw or throws CANCELLED
        // If generic error
        errorMessage = LocaleHelper.isArabic
            ? 'فشل اختيار التطبيقات: ${e.message}'
            : 'Failed to select apps: ${e.message}';
      }

      if (errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: AppConstants.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
}

/// Simple app info class
class AppInfo {
  final String name;
  final String packageName;
  final Widget icon; // Changed from String emoji to Widget
  final String category;

  const AppInfo(this.name, this.packageName, this.icon, this.category);
}
