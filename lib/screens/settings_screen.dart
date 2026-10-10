// lib/screens/settings_screen.dart
// Settings screen for app configuration

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:hisn/l10n/generated/app_localizations.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';

import '../utils/constants.dart';
import '../models/app_settings.dart';
import '../services/services.dart';
import '../services/prayer_service_helper.dart';
import '../utils/locale_helper.dart';
import '../services/content_scheduler.dart';
import '../providers/app_state_providers.dart';
import '../utils/error_handler.dart';
import '../services/estimated_location_service.dart';
import '../services/prayer_defaults_for_region.dart';
import '../widgets/review_request_dialog.dart';
import '../services/permission_request_queue.dart';
// import 'help_screen.dart';

/// SettingsScreen allows users to configure the app behavior.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with WidgetsBindingObserver {
  late AppSettings _settings;
  bool _isLoading = true;
  bool _isPrayerTrackingActionInProgress = false;
  bool _isCrashlyticsActionInProgress = false;
  final bool _showPermissionsSection = false;
  final Set<String> _expandedSections = {};
  int _saveToken = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadSettings();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Trigger a rebuild to re-check permissions when returning from settings
      setState(() {});
    }
  }

  void _loadSettings() {
    setState(() {
      _settings = ref.read(settingsNotifierProvider).value;
      _isLoading = false;
    });
  }

  Future<void> _saveSettings() async {
    final token = ++_saveToken;
    final settingsToSave = _settings;
    final oldPrefs = ref
        .read(settingsNotifierProvider)
        .value
        .contentPreferences;

    // Skip if a newer save was already requested (handles rapid check/uncheck)
    if (token != _saveToken) return;

    // T047: Persist Content Preferences (Quran/Adhkar) to SharedPreferences
    await StorageService.saveSettings(settingsToSave);

    if (token != _saveToken) return;

    // T049: Update frequency manager with interruption_interval_minutes
    FrequencyManager().updateInterval(
      settingsToSave.interruptionIntervalMinutes,
    );

    // Sync with native (iOS Shield / Android Service if applicable)
    await AppMonitorService().syncUnlockDuration(
      settingsToSave.interruptionIntervalMinutes,
    );

    if (token != _saveToken) return;

    // When content type preference changes, clear stale scheduled content
    // so the next overlay picks content matching the new preference (FR-006).
    if (!_listEquals(oldPrefs, settingsToSave.contentPreferences)) {
      await StorageService.clearScheduledContent();
      await ContentScheduler().scheduleNextContent(force: true);
    }
  }

  bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _updateSettings(
    AppSettings Function(AppSettings) updater,
  ) async {
    setState(() {
      _settings = updater(_settings);
    });
    await _saveSettings();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: const Center(
          child: CircularProgressIndicator(color: AppConstants.primaryGreen),
        ),
      );
    }

    final l10n = AppLocalizations.of(context);
    if (l10n == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: const Center(
          child: CircularProgressIndicator(color: AppConstants.primaryGreen),
        ),
      );
    }

    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.appBarTheme.backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          l10n.settingsTitle,
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.of(context).padding.bottom,
        ),
        children: [
          _buildFoldableSection(
            'frequency',
            '⚙️',
            l10n.settingsFrequencyTitle,
            _buildFrequencySection(l10n),
          ),
          _buildFoldableSection(
            'content_type',
            '📖',
            l10n.contentTypeSectionTitle,
            _buildContentTypeSection(l10n),
          ),
          _buildFoldableSection(
            'content',
            '📬',
            l10n.contentNotificationTitle,
            _buildContentNotificationSection(l10n),
          ),
          _buildFoldableSection(
            'adhan',
            '🕌',
            l10n.adhanSectionTitle,
            _buildAdhanSection(l10n),
          ),
          // _buildFoldableSection(
          //   'privacy',
          //   '🛡️',
          //   l10n.privacyAndData,
          //   _buildPrivacySection(l10n),
          // ),
          FutureBuilder<Map<String, bool>>(
            future: _checkAllPermissions(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const SizedBox.shrink();
              final data = snapshot.data!;
              final allGranted = data.values.every((granted) => granted);
              if (allGranted) return const SizedBox.shrink();

              return _buildFoldableSection(
                'permissions',
                '🔒',
                l10n.requiredPermissions,
                _buildPermissionsSection(l10n, data),
              );
            },
          ),
          _buildFoldableSection(
            'language',
            '🌐',
            l10n.languageSectionTitle,
            _buildLanguageSection(l10n),
          ),
          _buildFoldableSection(
            'theme',
            '🎨',
            l10n.themeSectionTitle,
            _buildThemeSection(l10n),
          ),
          _buildFoldableSection(
            'support',
            '💰',
            l10n.supportSectionTitle,
            _buildSupportSection(l10n),
          ),
          if (kDebugMode)
            _buildFoldableSection(
              'debug_tools',
              'DBG',
              'Debug Tools',
              _buildCrashlyticsDebugSection(),
            ),
          _buildFoldableSection(
            'other',
            '🔄',
            l10n.resetAllDataLabel,
            _buildResetSection(l10n),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildFoldableSection(
    String id,
    String icon,
    String title,
    Widget content,
  ) {
    if (id == 'permissions' && content is SizedBox) {
      return const SizedBox.shrink();
    }

    final isCollapsed = !_expandedSections.contains(id);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: _buildSectionHeader(icon, title, id, isCollapsed),
        ),
        AnimatedCrossFade(
          firstChild: content,
          secondChild: const SizedBox(width: double.infinity),
          crossFadeState: isCollapsed
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 100),
          sizeCurve: Curves.easeInOut,
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildSectionHeader(
    String icon,
    String title,
    String id,
    bool isCollapsed,
  ) {
    return InkWell(
      onTap: () {
        setState(() {
          if (isCollapsed) {
            _expandedSections.add(id);
          } else {
            _expandedSections.remove(id);
          }
        });
      },
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '$icon $title',
                style: TextStyle(
                  fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).textTheme.bodySmall?.color,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            Icon(
              isCollapsed ? Icons.chevron_right : Icons.expand_more,
              size: 20,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContentTypeSection(AppLocalizations l10n) {
    final isQuran = _settings.isQuranEnabled;
    final isAdhkar = _settings.isAdhkarEnabled;
    final isBoth = isQuran && isAdhkar;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildRadioOption(
          l10n.contentTypeBoth,
          isBoth,
          () => _updateSettings(
            (s) => s.copyWith(contentPreferences: ['quran', 'adhkar']),
          ),
        ),
        _buildRadioOption(
          l10n.contentTypeQuran,
          isQuran && !isAdhkar,
          () =>
              _updateSettings((s) => s.copyWith(contentPreferences: ['quran'])),
        ),
        _buildRadioOption(
          l10n.contentTypeAdhkar,
          isAdhkar && !isQuran,
          () => _updateSettings(
            (s) => s.copyWith(contentPreferences: ['adhkar']),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppConstants.primaryGreen.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline,
                size: 16,
                color: AppConstants.primaryGreen,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.contentTypeHint,
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    fontSize: 12,
                    color: AppConstants.primaryGreen,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Sentinel understood by ScreenTimeManager: re-apply the whole saved
  /// FamilyActivitySelection. iOS cannot hand bundle IDs back to Flutter, so the
  /// native side owns the selection and this is how it is re-armed.
  static const _kIOSScreenTimeSentinel = '__screen_time__';

  Future<void> _handleOverlayEnabledToggle(bool value) async {
    await _updateSettings((s) => s.copyWith(overlayEnabled: value));

    // Android reads overlay_enabled from preferences directly. iOS has no
    // overlay: its equivalent is the Screen Time shield, so the master switch
    // has to arm or clear that instead, or turning it off does nothing there.
    if (!Platform.isIOS) return;
    try {
      await AppMonitorService().applyShields(
        value ? const [_kIOSScreenTimeSentinel] : const <String>[],
      );
    } catch (e, s) {
      ErrorHandler.logError(
        '[Settings] Failed to ${value ? 'restore' : 'clear'} iOS shields: $e',
        error: e,
        stackTrace: s,
      );
    }
  }

  Widget _buildFrequencySection(AppLocalizations l10n) {
    final overlayEnabled = _settings.overlayEnabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: Colors.transparent,
          child: SwitchListTile(
            title: Text(
              l10n.overlayEnabledLabel,
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                fontSize: 15,
              ),
            ),
            subtitle: Text(
              l10n.overlayEnabledHint,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
            ),
            value: overlayEnabled,
            onChanged: _handleOverlayEnabledToggle,
            activeThumbColor: AppConstants.primaryGreen,
          ),
        ),
        if (!overlayEnabled) const SizedBox(height: 4),
        if (overlayEnabled) ...[
          const SizedBox(height: 8),
          ...AppConstants.interruptionIntervals.map((interval) {
            return _buildRadioOption(
              _getFrequencyLabel(interval, l10n),
              _settings.interruptionIntervalMinutes == interval,
              () => _updateSettings(
                (s) => s.copyWith(interruptionIntervalMinutes: interval),
              ),
            );
          }),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppConstants.primaryGreen.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 16,
                  color: AppConstants.primaryGreen,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _getFrequencyStatus(l10n),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      color: AppConstants.primaryGreen,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Material(
            color: Colors.transparent,
            // surfaceTintColor: AppConstants.secondaryGold,
            child: SwitchListTile(
              title: Text(
                l10n.showOverlayDuringUsageLabel,
                style: TextStyle(
                  fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                  fontSize: 15,
                ),
              ),
              subtitle: Text(
                l10n.showOverlayDuringUsageHint,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).textTheme.bodySmall?.color,
                ),
              ),
              value: _settings.showOverlayDuringUsage,
              onChanged: (value) => _updateSettings(
                (s) => s.copyWith(showOverlayDuringUsage: value),
              ),
              activeThumbColor: Colors.black,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.overlayDisplayDurationTitle,
            style: TextStyle(
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          ...AppConstants.overlayDisplayDurations.map((seconds) {
            return _buildRadioOption(
              _getOverlayDurationLabel(seconds, l10n),
              _settings.displayDuration == seconds,
              () =>
                  _updateSettings((s) => s.copyWith(displayDuration: seconds)),
            );
          }),
        ],
      ],
    );
  }

  String _getOverlayDurationLabel(int seconds, AppLocalizations l10n) {
    if (seconds <= 0) return l10n.overlayDisplayDurationManual;
    return l10n.overlayDisplayDurationSeconds(seconds);
  }

  Widget _buildContentNotificationSection(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...AppConstants.contentNotificationIntervals.map((interval) {
          return _buildRadioOption(
            _getContentNotificationLabel(interval, l10n),
            _settings.contentNotificationIntervalMinutes == interval,
            () => _updateSettings(
              (s) => s.copyWith(contentNotificationIntervalMinutes: interval),
            ),
          );
        }),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppConstants.primaryGreen.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline,
                size: 16,
                color: AppConstants.primaryGreen,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.contentNotificationHint,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: AppConstants.primaryGreen,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (kDebugMode) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _settings.contentNotificationIntervalMinutes <= 0
                ? null
                : _scheduleTestContentNotification,
            icon: const Icon(Icons.notifications_active_outlined, size: 18),
            label: Text(
              l10n.settingsTestNotificationIn3s,
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                fontSize: 13,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppConstants.primaryGreen,
              side: const BorderSide(color: AppConstants.primaryGreen),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAdhanSection(AppLocalizations l10n) {
    final prayerSettings = StorageService.loadPrayerSettings();
    final showLocationHelper =
        !_settings.prayerTrackingEnabled && !prayerSettings.enabled;

    final calcMethods = [
      ('egyptian', 'Egyptian General Authority of Survey'),
      ('north_america', 'Islamic Society of North America (ISNA)'),
      ('muslim_world_league', 'Muslim World League'),
      ('karachi', 'University of Islamic Sciences, Karachi'),
      ('dubai', 'Dubai'),
      ('kuwait', 'Kuwait'),
      ('umm_al_qura', 'Umm al-Qura, Makkah'),
      ('qatar', 'Qatar'),
      ('singapore', 'Majlis Ugama Islam Singapura'),
      ('moon_sighting_committee', 'Moonsighting Committee (Khalid Shawkat)'),
      ('turkey', 'Diyanet İşleri Başkanlığı, Turkey'),
      ('tehran', 'Institute of Geophysics, Tehran'),
    ];

    final madhabOptions = [
      ('shafi', 'Shafi\'i / Maliki / Hanbali'),
      ('hanafi', 'Hanafi'),
    ];

    final highLatOptions = [
      ('middle_of_the_night', 'Middle of the Night'),
      ('seventh_of_the_night', 'Seventh of the Night'),
      ('twilight_angle', 'Twilight Angle'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: Colors.transparent,
          child: Column(
            children: [
              SwitchListTile(
                title: Text(
                  l10n.adhanMuteLabel,
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    fontSize: 15,
                  ),
                ),
                subtitle: Text(
                  l10n.adhanMuteHint,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
                value: _settings.adhanMuted,
                onChanged: (value) =>
                    _updateSettings((s) => s.copyWith(adhanMuted: value)),
                activeThumbColor: AppConstants.primaryGreen,
              ),
              SwitchListTile(
                title: Text(
                  l10n.adhanVibrateLabel,
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    fontSize: 15,
                  ),
                ),
                subtitle: Text(
                  l10n.adhanVibrateHint,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
                value: _settings.adhanVibrate,
                onChanged: (value) =>
                    _updateSettings((s) => s.copyWith(adhanVibrate: value)),
                activeThumbColor: AppConstants.primaryGreen,
              ),
              _buildPrayerTrackingTile(
                l10n,
                showLocationHelper: showLocationHelper,
              ),
              _buildPrayerSettingSelector(
                label: l10n.prayerCalcMethodLabel,
                hint: l10n.prayerCalcMethodHint,
                currentValue: prayerSettings.calculationMethod,
                options: calcMethods,
                onChanged: (value) async {
                  final updated = prayerSettings.copyWith(
                    calculationMethod: value,
                  );
                  await PrayerServiceHelper.updatePrayerSettings(updated);
                  if (mounted) setState(() {});
                },
              ),
              _buildPrayerSettingSelector(
                label: l10n.prayerMadhabLabel,
                hint: l10n.prayerMadhabHint,
                currentValue: prayerSettings.madhab,
                options: madhabOptions,
                onChanged: (value) async {
                  final updated = prayerSettings.copyWith(madhab: value);
                  await PrayerServiceHelper.updatePrayerSettings(updated);
                  if (mounted) setState(() {});
                },
              ),
              _buildPrayerSettingSelector(
                label: l10n.prayerHighLatRuleLabel,
                hint: l10n.prayerHighLatRuleHint,
                currentValue: prayerSettings.highLatitudeRule,
                options: highLatOptions,
                onChanged: (value) async {
                  final updated = prayerSettings.copyWith(
                    highLatitudeRule: value,
                  );
                  await PrayerServiceHelper.updatePrayerSettings(updated);
                  if (mounted) setState(() {});
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPrayerSettingSelector({
    required String label,
    required String hint,
    required String currentValue,
    required List<(String, String)> options,
    required Future<void> Function(String) onChanged,
  }) {
    final currentLabel = options
        .firstWhere((o) => o.$1 == currentValue, orElse: () => options.first)
        .$2;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(
        label,
        style: TextStyle(
          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
          fontSize: 15,
        ),
      ),
      subtitle: Text(
        currentLabel,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          color: AppConstants.primaryGreen,
        ),
      ),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: () => _showOptionSheet(
        label: label,
        hint: hint,
        currentValue: currentValue,
        options: options,
        onChanged: onChanged,
      ),
    );
  }

  Future<void> _showOptionSheet({
    required String label,
    required String hint,
    required String currentValue,
    required List<(String, String)> options,
    required Future<void> Function(String) onChanged,
  }) async {
    String selected = currentValue;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  20 + MediaQuery.of(sheetContext).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Theme.of(ctx).dividerColor,
                          borderRadius: BorderRadius.circular(100),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      label,
                      style: TextStyle(
                        fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hint,
                      style: TextStyle(
                        fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        fontSize: 12,
                        color: Theme.of(ctx).textTheme.bodySmall?.color,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight:
                            MediaQuery.of(sheetContext).size.height * 0.55,
                      ),
                      child: SingleChildScrollView(
                        child: RadioGroup<String>(
                          groupValue: selected,
                          onChanged: (v) async {
                            if (v == null) return;
                            setSheetState(() => selected = v);
                            Navigator.of(sheetContext).pop();
                            await onChanged(v);
                          },
                          child: Column(
                            children: options.map((opt) {
                              return RadioListTile<String>(
                                contentPadding: EdgeInsets.zero,
                                value: opt.$1,
                                activeColor: AppConstants.primaryGreen,
                                title: Text(
                                  opt.$2,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 14,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPrayerTrackingTile(
    AppLocalizations l10n, {
    required bool showLocationHelper,
  }) {
    final warningColor = Theme.of(context).colorScheme.error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          title: Text(
            l10n.prayerTrackingLabel,
            style: TextStyle(
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
              fontSize: 15,
            ),
          ),
          subtitle: Text(
            l10n.prayerTrackingHint,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
          value: _settings.prayerTrackingEnabled,
          onChanged: _isPrayerTrackingActionInProgress
              ? null
              : (value) => _handlePrayerTrackingToggle(value, l10n: l10n),
          activeThumbColor: AppConstants.primaryGreen,
        ),
        if (showLocationHelper)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 16, end: 16),
            child: Text(
              l10n.prayerTrackingLocationNotSet,
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                fontSize: 11,
                color: warningColor,
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _handlePrayerTrackingToggle(
    bool enable, {
    required AppLocalizations l10n,
  }) async {
    if (_isPrayerTrackingActionInProgress) {
      return;
    }

    setState(() {
      _isPrayerTrackingActionInProgress = true;
    });

    try {
      if (enable) {
        final currentPrayerSettings = StorageService.loadPrayerSettings();
        if (currentPrayerSettings.enabled) {
          await _updateSettings((s) => s.copyWith(prayerTrackingEnabled: true));
          await PrayerServiceHelper.updatePrayerSettings(
            currentPrayerSettings.copyWith(enabled: true),
          );
          return;
        }

        await _showLocationSetupBottomSheet(l10n);
        return;
      }

      await _updateSettings((s) => s.copyWith(prayerTrackingEnabled: false));
      final currentPrayerSettings = StorageService.loadPrayerSettings();
      await PrayerServiceHelper.updatePrayerSettings(
        currentPrayerSettings.copyWith(enabled: false),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPrayerTrackingActionInProgress = false;
        });
      }
    }
  }

  Future<void> _showLocationSetupBottomSheet(AppLocalizations l10n) async {
    bool isResolvingLocation = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> handleEnableLocation() async {
              if (isResolvingLocation) return;
              setSheetState(() => isResolvingLocation = true);

              // Capture locale before any async gap (lint: use_build_context_synchronously).
              final localeCountryCode = Localizations.localeOf(
                sheetContext,
              ).countryCode;

              // Start IP estimation immediately — runs concurrently with GPS.
              // IP gives reliable country code (actual geography vs. device locale setting).
              final ipFuture =
                  EstimatedLocationService.fetchEstimatedLocation();

              double? lat;
              double? lng;
              String locationSource = 'device';
              String? countryCode;

              // 1. Try GPS (request permission → get location).
              final permissionGranted =
                  await PrayerServiceHelper.requestLocationPermission();
              if (permissionGranted) {
                final location = await PrayerServiceHelper.getCurrentLocation();
                if (location != null &&
                    location.containsKey('latitude') &&
                    location.containsKey('longitude')) {
                  lat = location['latitude'];
                  lng = location['longitude'];
                }
              }

              // 2. Await IP estimate (already running). Use its coordinates if GPS
              //    failed, and always prefer its country code over device locale.
              final estimate = await ipFuture;
              if (estimate != null) {
                if (lat == null || lng == null) {
                  lat = estimate.latitude;
                  lng = estimate.longitude;
                  locationSource = estimate.source;
                }
                countryCode = estimate.countryCode;
              }

              // Fall back to device locale country only when IP returned none.
              countryCode ??= localeCountryCode;

              if (sheetContext.mounted) Navigator.of(sheetContext).pop();

              if (lat == null || lng == null) {
                if (mounted) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(content: Text(l10n.prayerTrackingEstimatedFailed)),
                  );
                }
                return;
              }

              // Auto-select calculation method, madhab, and high-latitude rule
              // based on country + latitude. User can override in settings.
              final regionDefaults = PrayerDefaultsForRegion.forLocation(
                latitude: lat,
                longitude: lng,
                countryCode: countryCode,
              );

              final updatedPrayerSettings = StorageService.loadPrayerSettings()
                  .copyWith(
                    enabled: true,
                    latitude: lat,
                    longitude: lng,
                    locationSource: locationSource,
                    calculationMethod: regionDefaults.calculationMethod,
                    madhab: regionDefaults.madhab,
                    highLatitudeRule: regionDefaults.highLatitudeRule,
                  );

              await _updateSettings(
                (s) => s.copyWith(prayerTrackingEnabled: true),
              );
              await PrayerServiceHelper.updatePrayerSettings(
                updatedPrayerSettings,
              );

              if (mounted && locationSource == 'ipEstimate') {
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(content: Text(l10n.prayerTrackingEstimatedEnabled)),
                );
              }
            }

            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  20 + MediaQuery.of(sheetContext).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Theme.of(context).dividerColor,
                          borderRadius: BorderRadius.circular(100),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.prayerTrackingLocationRequiredTitle,
                      style: TextStyle(
                        fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.prayerTrackingLocationRequiredBody,
                      style: TextStyle(
                        fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        fontSize: 13,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.prayerTrackingLocationHint,
                      style: TextStyle(
                        fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        fontSize: 12,
                        color: Theme.of(
                          context,
                        ).textTheme.bodySmall?.color?.withAlpha(180),
                        height: 1.4,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isResolvingLocation
                            ? null
                            : handleEnableLocation,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppConstants.primaryGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: isResolvingLocation
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                l10n.prayerTrackingEnableLocation,
                                style: TextStyle(
                                  fontFamily: LocaleHelper.isArabic
                                      ? 'Amiri'
                                      : 'Inter',
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: isResolvingLocation
                            ? null
                            : () => Navigator.of(sheetContext).pop(),
                        child: Text(
                          l10n.prayerTrackingNotNow,
                          style: TextStyle(
                            fontFamily: LocaleHelper.isArabic
                                ? 'Amiri'
                                : 'Inter',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPermissionsSection(
    AppLocalizations l10n,
    Map<String, bool> permissionStatus,
  ) {
    if (!_showPermissionsSection) return const SizedBox.shrink();

    final usageGranted = permissionStatus['usage'] ?? false;
    final overlayGranted = permissionStatus['overlay'] ?? false;
    final notificationGranted = permissionStatus['notification'] ?? false;
    final locationGranted = permissionStatus['location'] ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppConstants.error.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            children: [
              if (!usageGranted)
                _buildPermissionTile(
                  l10n: l10n,
                  icon: Icons.data_usage_rounded,
                  title: l10n.usageAccessLabel,
                  subtitle: l10n.usageAccessHint,
                  isGranted: usageGranted,
                  onTap: _openUsageAccessSettings,
                ),
              if (!usageGranted && (!overlayGranted || !notificationGranted))
                const SizedBox(height: 8),
              if (!overlayGranted)
                _buildPermissionTile(
                  l10n: l10n,
                  icon: Icons.layers_rounded,
                  title: l10n.overlayPermissionLabel,
                  subtitle: l10n.overlayPermissionHint,
                  isGranted: overlayGranted,
                  onTap: _openOverlaySettings,
                ),
              if (!overlayGranted && !notificationGranted)
                const SizedBox(height: 8),
              if (!notificationGranted)
                _buildPermissionTile(
                  l10n: l10n,
                  icon: Icons.notifications_active_rounded,
                  title: l10n.notificationPermissionLabel,
                  subtitle: l10n.notificationPermissionHint,
                  isGranted: notificationGranted,
                  onTap: _requestNotificationPermission,
                ),
              if (!notificationGranted && !locationGranted)
                const SizedBox(height: 8),
              if (!locationGranted)
                _buildPermissionTile(
                  l10n: l10n,
                  icon: Icons.location_on_rounded,
                  title: l10n.locationPermissionLabel,
                  subtitle: l10n.locationPermissionHint,
                  isGranted: locationGranted,
                  onTap: _requestLocationPermission,
                ),
            ],
          ),
        ),
      ],
    );
  }

  // Note: Localized helpers for permissions are above

  static const _contentNotificationChannel = MethodChannel(
    'com.ahmed.app/content_notification',
  );

  Future<void> _scheduleTestContentNotification() async {
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return;

    try {
      var content = StorageService.getNextScheduledContent();
      if (content == null) {
        await ContentScheduler().scheduleNextContent();
        content = StorageService.getNextScheduledContent();
      }
      if (content == null || !mounted) return;

      final navigationArgs = <String, dynamic>{
        'contentType': content.isQuran ? 'quran' : 'hisn',
      };
      if (content.isQuran && content.surahId != null) {
        navigationArgs['surahId'] = content.surahId;
        if (content.ayahNum != null) {
          navigationArgs['ayahNum'] = content.ayahNum;
        }
      } else if (content.isSupplication) {
        navigationArgs['categoryName'] = content.categoryName;
        if (content.adhkarId > 0) {
          navigationArgs['adhkarId'] = content.adhkarId;
        }
      }
      await StorageService.setContentNotificationNavigationArgs(navigationArgs);

      var title = content.isQuran ? 'Quran Kareem' : 'Hisn Al Muslim';
      var body =
          (content.arabic ?? '') +
          (content.reference.isNotEmpty ? '\n${content.reference}' : '');
      title = title.replaceAll(RegExp(r'[()]'), '');
      body = body.replaceAll(RegExp(r'[()]'), '');

      await _contentNotificationChannel
          .invokeMethod('scheduleContentNotification', {
            'title': title,
            'body': body,
            'delaySeconds': 3,
            'contentType': content.isQuran ? 'quran' : 'hisn',
            'surahId': content.surahId,
            'ayahNum': content.ayahNum,
            'endAyahNum': content.endAyahNum,
            'reference': content.reference,
            'categoryName': content.categoryName,
            'adhkarId': content.adhkarId,
          });
      await StorageService.setContentNotificationShowing(true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.settingsContentNotificationIn3s),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.settingsFailedWithError(e.toString()))),
        );
      }
    }
  }

  Future<Map<String, bool>> _checkAllPermissions() async {
    final notificationStatus = await Permission.notification.status;
    final overlayStatus = await Permission.systemAlertWindow.status;
    final usageStatus = await AppMonitorService().hasUsageStatsPermission();
    return {
      'usage': usageStatus,
      'overlay': overlayStatus.isGranted,
      'notification': notificationStatus.isGranted,
      'location': await Permission.location.isGranted,
    };
  }

  Widget _buildPermissionTile({
    required AppLocalizations l10n,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isGranted,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: isGranted ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isGranted
              ? AppConstants.primaryGreen.withValues(alpha: 0.1)
              : AppConstants.error.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: isGranted ? AppConstants.primaryGreen : AppConstants.error,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).textTheme.bodyLarge?.color,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                      fontSize: 11,
                      color: Theme.of(context).textTheme.bodySmall?.color,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: isGranted
                    ? AppConstants.primaryGreen.withValues(alpha: 0.2)
                    : AppConstants.error.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                isGranted ? l10n.permissionGranted : l10n.permissionFix,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isGranted
                      ? AppConstants.primaryGreen
                      : AppConstants.error,
                ),
              ),
            ),
          ],
        ),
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

  // void _showAndroidBatteryGuide() {
  //   final l10n = AppLocalizations.of(context);
  //   if (l10n == null) return;

  //   if (defaultTargetPlatform != TargetPlatform.android) {
  //     _showInfoDialog(
  //       'Not available',
  //       'This guide is only needed on Android devices.',
  //     );
  //     return;
  //   }

  //   showDialog(
  //     context: context,
  //     builder: (context) => AlertDialog(
  //       title: Text(l10n.settingsBatteryGuideTitle),
  //       content: Text(l10n.settingsBatteryGuideBody),
  //       actions: [
  //         TextButton(
  //           onPressed: _openBatteryOptimizationSettings,
  //           child: Text(l10n.settingsBatterySettings),
  //         ),
  //         TextButton(
  //           onPressed: _openAutoStartSettings,
  //           child: Text(l10n.settingsAutoStart),
  //         ),
  //         TextButton(
  //           onPressed: () async {
  //             await AppMonitorService().requestIgnoreBatteryOptimizations();
  //           },
  //           child: Text(l10n.settingsWhitelistHisn),
  //         ),
  //         TextButton(
  //           onPressed: () => Navigator.pop(context),
  //           child: Text(l10n.cancel),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  // void _openBatteryOptimizationSettings() {
  //   const intent = AndroidIntent(
  //     action: 'android.settings.IGNORE_BATTERY_OPTIMIZATION_SETTINGS',
  //     flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
  //   );
  //   intent.launch();
  // }

  // Future<void> _openAutoStartSettings() async {
  //   final intents = <AndroidIntent>[
  //     const AndroidIntent(
  //       componentName:
  //           'com.miui.securitycenter/com.miui.permcenter.autostart.AutoStartManagementActivity',
  //       flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
  //     ),
  //     const AndroidIntent(
  //       componentName:
  //           'com.coloros.safecenter/com.coloros.safecenter.permission.startup.StartupAppListActivity',
  //       flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
  //     ),
  //     const AndroidIntent(
  //       componentName:
  //           'com.iqoo.secure/com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity',
  //       flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
  //     ),
  //     const AndroidIntent(
  //       componentName:
  //           'com.huawei.systemmanager/com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity',
  //       flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
  //     ),
  //   ];

  //   for (final intent in intents) {
  //     try {
  //       await intent.launch();
  //       return;
  //     } catch (_) {
  //       // Try the next OEM-specific intent.
  //     }
  //   }

  //   const fallback = AndroidIntent(
  //     action: 'android.settings.APPLICATION_DETAILS_SETTINGS',
  //     data: 'package:com.ahmed.hisn',
  //     flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
  //   );
  //   await fallback.launch();
  // }

  Future<void> _requestNotificationPermission() async {
    final status = await Permission.notification.status;
    if (status.isPermanentlyDenied) {
      await openAppSettings();
    } else {
      await PermissionRequestQueue.request(Permission.notification);
    }
    setState(() {}); // Trigger rebuild to update status
  }

  Future<void> _requestLocationPermission() async {
    final status = await Permission.location.status;
    if (status.isPermanentlyDenied) {
      await openAppSettings();
    } else {
      await PermissionRequestQueue.request(Permission.location);
    }
    setState(() {}); // Trigger rebuild to update status
  }

  // ...

  String _getFrequencyLabel(int interval, AppLocalizations l10n) {
    switch (interval) {
      case 0:
        return l10n.frequencyAlways;
      case 10:
        return l10n.frequencyEvery10Min;
      case 20:
        return l10n.frequencyEvery20Min;
      case 30:
        return l10n.frequencyEvery30Min;
      case 60:
        return l10n.frequencyEvery60Min;
      default:
        return LocaleHelper.localizeDigits(l10n.minutesShort(interval));
    }
  }

  // ...

  String _getContentNotificationLabel(int interval, AppLocalizations l10n) {
    switch (interval) {
      case 0:
        return l10n.contentNotificationOff;
      case 30:
        return l10n.contentNotification30Min;
      case 60:
        return l10n.contentNotification60Min;
      case 120:
        return l10n.contentNotification120Min;
      default:
        return LocaleHelper.localizeDigits(l10n.minutesShort(interval));
    }
  }

  // ...

  String _getFrequencyStatus(AppLocalizations l10n) {
    final manager = FrequencyManager();
    if (manager.intervalMinutes == 0) {
      return l10n.frequencyStatusActive;
    }

    if (manager.lastInterruptionTime == null) {
      return l10n.frequencyStatusNextTrigger;
    }

    final now = DateTime.now();
    final difference = now.difference(manager.lastInterruptionTime!);
    final remainingMinutes = manager.intervalMinutes - difference.inMinutes;

    if (remainingMinutes <= 0) {
      return l10n.frequencyStatusReady;
    } else {
      return LocaleHelper.localizeDigits(
        l10n.frequencyStatusCountdown(remainingMinutes),
      );
    }
  }

  Widget _buildLanguageSection(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildRadioOption(
          l10n.languageArabic,
          _settings.appLanguage == 'ar',
          () => _updateSettings((s) => s.copyWith(appLanguage: 'ar')),
        ),
        _buildRadioOption(
          l10n.languageEnglish,
          _settings.appLanguage == 'en',
          () => _updateSettings((s) => s.copyWith(appLanguage: 'en')),
        ),
      ],
    );
  }

  Widget _buildThemeSection(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _buildThemeButton(l10n, l10n.themeDark, 'dark', true),
            const SizedBox(width: 8),
            _buildThemeButton(l10n, l10n.themeLight, 'light', true),
            const SizedBox(width: 8),
            _buildThemeButton(l10n, l10n.themeAuto, 'auto', true),
          ],
        ),
      ],
    );
  }

  Widget _buildThemeButton(
    AppLocalizations l10n,
    String label,
    String value,
    bool enabled,
  ) {
    final isSelected = _settings.theme == value;
    return Expanded(
      child: GestureDetector(
        onTap: enabled
            ? () => _updateSettings((s) => s.copyWith(theme: value))
            : null,
        child: Builder(
          builder: (context) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            return Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppConstants.primaryGreen
                    : isDark
                    ? AppConstants.overlayLight
                    : AppConstants.overlayDark,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  enabled ? label : '$label (${l10n.comingSoon})',
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    fontSize: 13,
                    color: isSelected
                        ? Colors.white
                        : enabled
                        ? (isDark
                              ? AppConstants.textSecondary
                              : AppConstants.textSecondaryLight)
                        : (isDark
                                  ? AppConstants.textSecondary
                                  : AppConstants.textSecondaryLight)
                              .withValues(alpha: 0.5),
                    fontWeight: isSelected ? FontWeight.w600 : null,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSupportSection(AppLocalizations l10n) {
    final isArabic = LocaleHelper.isArabic;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppConstants.primaryGreen.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppConstants.primaryGreen.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            children: [
              Text(
                l10n.donationDescription,
                style: TextStyle(
                  fontFamily: isArabic ? 'Amiri' : 'Inter',
                  fontSize: 13,
                  color: AppConstants.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => showReviewRequestDialog(context),
                  icon: const Icon(Icons.favorite, size: 20),
                  label: Text(
                    l10n.donateButtonLabel,
                    style: TextStyle(
                      fontFamily: isArabic ? 'Amiri' : 'Inter',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.primaryGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCrashlyticsDebugSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Crashlytics test actions (debug only).',
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            fontSize: 13,
            color: Theme.of(context).textTheme.bodySmall?.color,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _isCrashlyticsActionInProgress
                ? null
                : _sendCrashlyticsNonFatalTest,
            icon: const Icon(Icons.bug_report_outlined, size: 18),
            label: Text(
              'Send Non-Fatal Test',
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                fontSize: 13,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppConstants.primaryGreen,
              side: const BorderSide(color: AppConstants.primaryGreen),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _isCrashlyticsActionInProgress
                ? null
                : _confirmAndTriggerFatalCrashlyticsTest,
            icon: const Icon(Icons.warning_amber_rounded, size: 18),
            label: Text(
              'Trigger Fatal Crash Test',
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.error,
              foregroundColor: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Fatal test will immediately close the app.',
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            fontSize: 11,
            color: AppConstants.error,
          ),
        ),
      ],
    );
  }

  Future<void> _sendCrashlyticsNonFatalTest() async {
    setState(() {
      _isCrashlyticsActionInProgress = true;
    });

    try {
      final exception = StateError(
        'Manual non-fatal Crashlytics test from SettingsScreen',
      );
      ErrorHandler.logError(
        '[Crashlytics Test] Manual non-fatal test triggered from settings',
        error: exception,
        stackTrace: StackTrace.current,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Non-fatal Crashlytics test sent.')),
      );
    } catch (e, st) {
      ErrorHandler.logError(
        '[Crashlytics Test] Failed to send non-fatal test',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to send non-fatal test: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isCrashlyticsActionInProgress = false;
        });
      }
    }
  }

  Future<void> _confirmAndTriggerFatalCrashlyticsTest() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Trigger Fatal Crash?'),
        content: const Text(
          'This will intentionally crash the app to test Crashlytics fatal reporting.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Crash App'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _isCrashlyticsActionInProgress = true;
    });

    try {
      await FirebaseCrashlytics.instance.log(
        '[Crashlytics Test] Manual fatal crash triggered from settings',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Triggering fatal Crashlytics test...'),
            duration: Duration(seconds: 1),
          ),
        );
      }

      await Future<void>.delayed(const Duration(milliseconds: 150));
      FirebaseCrashlytics.instance.crash();
    } catch (e, st) {
      ErrorHandler.logError(
        '[Crashlytics Test] Failed to trigger fatal crash test',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to trigger fatal test: $e')),
      );
      setState(() {
        _isCrashlyticsActionInProgress = false;
      });
    }
  }

  // Widget _buildOtherSection(AppLocalizations l10n) {
  //   return Column(
  //     crossAxisAlignment: CrossAxisAlignment.start,
  //     children: [
  //       _buildListTile(
  //         '🔄 ${l10n.resetAllDataLabel}',
  //         Icons.chevron_right,
  //         _showResetDialog,
  //       ),
  //       _buildListTile(
  //         '📄 ${l10n.privacyPolicy}',
  //         Icons.chevron_right,
  //         () => _showInfoDialog(l10n.privacyPolicy, l10n.comingSoon),
  //       ),
  //       _buildListTile('❓ ${l10n.helpAndFaq}', Icons.chevron_right, () {
  //         Navigator.push(
  //           context,
  //           MaterialPageRoute(builder: (context) => const HelpScreen()),
  //         );
  //       }),
  //       _buildListTile(
  //         l10n.settingsBatteryGuide,
  //         Icons.chevron_right,
  //         _showAndroidBatteryGuide,
  //       ),
  //       _buildListTile(
  //         'ℹ️ ${l10n.aboutHesn}',
  //         Icons.chevron_right,
  //         _showAboutDialog,
  //       ),
  //     ],
  //   );
  // }

  // Widget _buildListTile(String title, IconData trailing, VoidCallback onTap) {
  //   return GestureDetector(
  //     onTap: onTap,
  //     child: Builder(
  //       builder: (context) {
  //         final isDark = Theme.of(context).brightness == Brightness.dark;
  //         return Container(
  //           padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
  //           margin: const EdgeInsets.only(bottom: 8),
  //           decoration: BoxDecoration(
  //             color: isDark
  //                 ? AppConstants.overlayLight
  //                 : AppConstants.overlayDark,
  //             borderRadius: BorderRadius.circular(12),
  //           ),
  //           child: Row(
  //             children: [
  //               Text(
  //                 title,
  //                 style: TextStyle(
  //                   fontFamily: 'Inter',
  //                   fontSize: 15,
  //                   color: Theme.of(context).textTheme.bodyLarge?.color,
  //                 ),
  //               ),
  //               const Spacer(),
  //               Icon(
  //                 trailing,
  //                 color: Theme.of(context).textTheme.bodySmall?.color,
  //                 size: 20,
  //               ),
  //             ],
  //           ),
  //         );
  //       },
  //     ),
  //   );
  // }

  Widget _buildRadioOption(String label, bool isSelected, VoidCallback onTap) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: isDark ? AppConstants.overlayLight : AppConstants.overlayDark,
        // Draw the border on the Material if selected
        shape: isSelected
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(
                  color: AppConstants.primaryGreen,
                  width: 2,
                ),
              )
            : RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? AppConstants.primaryGreen
                          : (isDark
                                ? AppConstants.textSecondary
                                : AppConstants.textSecondaryLight),
                      width: 2,
                    ),
                  ),
                  child: isSelected
                      ? Center(
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppConstants.primaryGreen,
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    color: Theme.of(context).textTheme.bodyLarge?.color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResetSection(AppLocalizations l10n) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => _showResetDialog(l10n),
        icon: const Icon(Icons.restore, size: 20),
        label: Text(
          l10n.resetAllDataLabel,
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            fontWeight: FontWeight.bold,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppConstants.error,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  void _showResetDialog(AppLocalizations l10n) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppConstants.backgroundDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          l10n.resetDataConfirmationTitle,
          style: const TextStyle(color: AppConstants.textPrimary),
        ),
        content: Text(
          l10n.resetDataConfirmationContent,
          style: const TextStyle(color: AppConstants.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              await StorageService.clearAll();
              navigator.pop();
              _loadSettings();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.error,
            ),
            child: Text(l10n.reset),
          ),
        ],
      ),
    );
  }

  // void _showAboutDialog() {
  //   final l10n = AppLocalizations.of(context);
  //   if (l10n == null) return;
  //   _showInfoDialog(l10n.aboutHesn, l10n.aboutHesnContent);
  // }

  // void _showInfoDialog(String title, String content) {
  //   final l10n = AppLocalizations.of(context);
  //   if (l10n == null) return;
  //   showDialog(
  //     context: context,
  //     builder: (context) => AlertDialog(
  //       backgroundColor: AppConstants.backgroundDark,
  //       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
  //       title: Text(
  //         title,
  //         style: const TextStyle(color: AppConstants.textPrimary),
  //       ),
  //       content: Text(
  //         content,
  //         style: const TextStyle(color: AppConstants.textSecondary),
  //       ),
  //       actions: [
  //         TextButton(
  //           onPressed: () => Navigator.pop(context),
  //           child: Text(l10n.ok),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  //   Widget _buildPrivacySection(AppLocalizations l10n) {
  //     return Column(
  //       crossAxisAlignment: CrossAxisAlignment.start,
  //       children: [
  //         ListTile(
  //           leading: const Icon(
  //             Icons.privacy_tip_outlined,
  //             color: AppConstants.primaryGreen,
  //           ),
  //           title: Text(l10n.privacyPolicy),
  //           subtitle: Text(l10n.privacyPolicySubtitle),
  //           trailing: const Icon(Icons.chevron_right),
  //           onTap: () {
  //             _showInfoDialog(l10n.privacyPolicy, l10n.privacyPolicyContent);
  //           },
  //         ),
  //         ListTile(
  //           leading: const Icon(
  //             Icons.download_outlined,
  //             color: AppConstants.primaryGreen,
  //           ),
  //           title: Text(l10n.exportData),
  //           subtitle: Text(l10n.exportDataSubtitle),
  //           trailing: const Icon(Icons.chevron_right),
  //           onTap: () => _exportUserData(),
  //         ),
  //         ListTile(
  //           leading: const Icon(
  //             Icons.delete_forever_outlined,
  //             color: AppConstants.error,
  //           ),
  //           title: Text(l10n.clearAllDataButton),
  //           subtitle: Text(l10n.clearDataSubtitle),
  //           trailing: const Icon(Icons.chevron_right),
  //           onTap: () => _showClearDataDialog(),
  //         ),
  //       ],
  //     );
  //   }

  //   Future<void> _exportUserData() async {
  //     final l10n = AppLocalizations.of(context);
  //     if (l10n == null) return;
  //     try {
  //       final data = {
  //         'settings': StorageService.loadSettings().toJson(),
  //         'statistics': StorageService.loadStatistics().toJson(),
  //         'bookmarks': StorageService.loadBookmarks()
  //             .map((b) => b.toJson())
  //             .toList(),
  //         'blockedApps': StorageService.loadBlockedApps()
  //             .map((a) => a.toJson())
  //             .toList(),
  //         'exportDate': DateTime.now().toIso8601String(),
  //       };

  //       final jsonString = const JsonEncoder.withIndent('  ').convert(data);

  //       // Show data in dialog (in production, could save to file or share)
  //       _showInfoDialog(
  //         l10n.exportedDataTitle,
  //         l10n.exportedDataContent(
  //           jsonString.substring(
  //             0,
  //             jsonString.length > 500 ? 500 : jsonString.length,
  //           ),
  //         ),
  //       );
  //     } catch (e) {
  //       if (!mounted) return;
  //       ScaffoldMessenger.of(context).showSnackBar(
  //         SnackBar(content: Text(l10n.errorExportingData(e.toString()))),
  //       );
  //     }
  //   }

  //   void _showClearDataDialog() {
  //     final l10n = AppLocalizations.of(context);
  //     if (l10n == null) return;
  //     showDialog(
  //       context: context,
  //       builder: (context) => AlertDialog(
  //         backgroundColor: AppConstants.backgroundDark,
  //         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
  //         title: Text(
  //           l10n.clearDataConfirmationTitle,
  //           style: const TextStyle(color: AppConstants.textPrimary),
  //         ),
  //         content: Text(
  //           l10n.clearDataConfirmationContent,
  //           style: const TextStyle(color: AppConstants.textSecondary),
  //         ),
  //         actions: [
  //           TextButton(
  //             onPressed: () => Navigator.pop(context),
  //             child: Text(l10n.cancel),
  //           ),
  //           ElevatedButton(
  //             onPressed: () {
  //               Navigator.pop(context);
  //               _clearAllData();
  //             },
  //             style: ElevatedButton.styleFrom(
  //               backgroundColor: AppConstants.error,
  //             ),
  //             child: Text(l10n.clearAllDataButton),
  //           ),
  //         ],
  //       ),
  //     );
  //   }

  //   Future<void> _clearAllData() async {
  //     final l10n = AppLocalizations.of(context);
  //     if (l10n == null) return;
  //     try {
  //       await StorageService.clearAll();
  //       // Also clear SharedPreferences
  //       final prefs = await SharedPreferences.getInstance();
  //       await prefs.clear();

  //       if (!mounted) return;

  //       ScaffoldMessenger.of(context).showSnackBar(
  //         SnackBar(
  //           content: Text(l10n.allDataClearedSuccess),
  //           backgroundColor: AppConstants.success,
  //         ),
  //       );
  //       // Reload settings
  //       _loadSettings();
  //     } catch (e) {
  //       if (!mounted) return;
  //       ScaffoldMessenger.of(context).showSnackBar(
  //         SnackBar(
  //           content: Text(l10n.errorClearingData(e.toString())),
  //           backgroundColor: AppConstants.error,
  //         ),
  //       );
  //     }
  //   }
}
