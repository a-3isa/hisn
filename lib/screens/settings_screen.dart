// lib/screens/settings_screen.dart
// Settings screen for app configuration

import 'package:flutter/material.dart';
import 'package:hisn/l10n/app_localizations.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';

import '../utils/constants.dart';
import '../models/app_settings.dart';
import '../services/services.dart';
import '../utils/locale_helper.dart';

/// SettingsScreen allows users to configure the app behavior.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  late AppSettings _settings;
  bool _isLoading = true;
  bool _showPermissionsSection = true;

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
      _settings = StorageService.loadSettings();
      _isLoading = false;
    });
  }

  Future<void> _saveSettings() async {
    await StorageService.saveSettings(_settings);
    // Update frequency manager with new interval
    FrequencyManager().updateInterval(_settings.interruptionIntervalMinutes);

    // Sync with native (iOS Shield / Android Service if applicable)
    await AppMonitorService().syncUnlockDuration(
      _settings.interruptionIntervalMinutes,
    );
  }

  void _updateSettings(AppSettings Function(AppSettings) updater) {
    setState(() {
      _settings = updater(_settings);
    });
    _saveSettings();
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
          LocaleHelper.isArabic ? 'الإعدادات' : 'Settings',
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
          _buildFrequencySection(),
          const SizedBox(height: 24),
          _buildContentNotificationSection(),
          const SizedBox(height: 24),
          _buildAdhanSection(),
          const SizedBox(height: 24),
          _buildPermissionsSection(),
          const SizedBox(height: 24),
          _buildLanguageSection(),
          const SizedBox(height: 24),
          _buildThemeSection(),
          const SizedBox(height: 24),
          _buildSupportSection(),
          const SizedBox(height: 24),
          _buildOtherSection(),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String icon, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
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
    );
  }

  Widget _buildFrequencySection() {
    final l10n = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('⚙️', l10n.settingsFrequencyTitle),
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
            onChanged: (value) =>
                _updateSettings((s) => s.copyWith(showOverlayDuringUsage: value)),
            activeColor: AppConstants.primaryGreen,
          ),
        ),
      ],
    );
  }

  Widget _buildPermissionsSection() {
    return FutureBuilder<Map<String, bool>>(
      future: _checkAllPermissions(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();

        final usageGranted = snapshot.data?['usage'] ?? false;
        final overlayGranted = snapshot.data?['overlay'] ?? false;
        final notificationGranted = snapshot.data?['notification'] ?? false;
        final locationGranted = snapshot.data?['location'] ?? false;
        final allGranted =
            usageGranted &&
            overlayGranted &&
            notificationGranted &&
            locationGranted;

        // Hide section if all permissions are granted
        if (allGranted) return const SizedBox.shrink();

        if (!_showPermissionsSection) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildSectionHeader(
                  '🔒',
                  LocaleHelper.isArabic
                      ? 'الصلاحيات المطلوبة'
                      : 'Required Permissions',
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  color: Theme.of(context).textTheme.bodySmall?.color,
                  onPressed: () =>
                      setState(() => _showPermissionsSection = false),
                ),
              ],
            ),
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
                      icon: Icons.data_usage_rounded,
                      title: LocaleHelper.isArabic
                          ? 'إذن الوصول للاستخدام'
                          : 'Usage Access',
                      subtitle: LocaleHelper.isArabic
                          ? 'للكشف عن التطبيقات المفتوحة'
                          : 'To detect which apps are opened',
                      isGranted: usageGranted,
                      onTap: _openUsageAccessSettings,
                    ),
                  if (!usageGranted &&
                      (!overlayGranted || !notificationGranted))
                    const SizedBox(height: 8),

                  if (!overlayGranted)
                    _buildPermissionTile(
                      icon: Icons.layers_rounded,
                      title: LocaleHelper.isArabic
                          ? 'العرض فوق التطبيقات'
                          : 'Display Over Apps',
                      subtitle: LocaleHelper.isArabic
                          ? 'لإظهار شاشة التذكير'
                          : 'To show reminder overlay',
                      isGranted: overlayGranted,
                      onTap: _openOverlaySettings,
                    ),
                  if (!overlayGranted && !notificationGranted)
                    const SizedBox(height: 8),

                  if (!notificationGranted)
                    _buildPermissionTile(
                      icon: Icons.notifications_active_rounded,
                      title: LocaleHelper.isArabic
                          ? 'الإشعارات'
                          : 'Notifications',
                      subtitle: LocaleHelper.isArabic
                          ? 'لإشعارات أوقات الصلاة'
                          : 'For prayer time notifications',
                      isGranted: notificationGranted,
                      onTap: _requestNotificationPermission,
                    ),
                  if (!notificationGranted && !locationGranted)
                    const SizedBox(height: 8),

                  if (!locationGranted)
                    _buildPermissionTile(
                      icon: Icons.location_on_rounded,
                      title: LocaleHelper.isArabic ? 'الموقع' : 'Location',
                      subtitle: LocaleHelper.isArabic
                          ? 'لتحديد أوقات الصلاة بدقة'
                          : 'For accurate prayer times',
                      isGranted: locationGranted,
                      onTap: _requestLocationPermission,
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<Map<String, bool>> _checkAllPermissions() async {
    final notificationStatus = await Permission.notification.status;
    final overlayStatus = await Permission.systemAlertWindow.status;
    final usageStatus = await AppMonitorService().hasUsageStatsPermission();
    print("usageStatus: $usageStatus");
    print("overlayStatus: ${overlayStatus.isGranted}");
    print("notificationStatus: ${notificationStatus.isGranted}");

    return {
      'usage': usageStatus,
      'overlay': overlayStatus.isGranted,
      'notification': notificationStatus.isGranted,
      'location': await Permission.location.isGranted,
    };
  }

  Widget _buildPermissionTile({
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
                isGranted
                    ? (LocaleHelper.isArabic ? 'ممنوح' : 'OK')
                    : (LocaleHelper.isArabic ? 'إصلاح' : 'FIX'),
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

  Future<void> _requestNotificationPermission() async {
    final status = await Permission.notification.status;
    if (status.isPermanentlyDenied) {
      await openAppSettings();
    } else {
      await Permission.notification.request();
    }
    setState(() {}); // Trigger rebuild to update status
  }

  Future<void> _requestLocationPermission() async {
    final status = await Permission.location.status;
    if (status.isPermanentlyDenied) {
      await openAppSettings();
    } else {
      await Permission.location.request();
    }
    setState(() {}); // Trigger rebuild to update status
  }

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
        return '$interval min';
    }
  }

  Widget _buildContentNotificationSection() {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('📬', l10n.contentNotificationTitle),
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
      ],
    );
  }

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
        return '$interval min';
    }
  }

  Widget _buildAdhanSection() {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('🕌', l10n.adhanSectionTitle),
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
                activeColor: AppConstants.primaryGreen,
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
                activeColor: AppConstants.primaryGreen,
              ),
            ],
          ),
        ),
      ],
    );
  }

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
      return l10n.frequencyStatusCountdown(remainingMinutes);
    }
  }

  Widget _buildLanguageSection() {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('🌐', LocaleHelper.isArabic ? 'اللغة' : 'LANGUAGE'),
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

  Widget _buildThemeSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('🎨', 'THEME'),
        Row(
          children: [
            _buildThemeButton('Dark', 'dark', true),
            const SizedBox(width: 8),
            _buildThemeButton('Light', 'light', true),
            const SizedBox(width: 8),
            _buildThemeButton('Auto', 'auto', true),
          ],
        ),
      ],
    );
  }

  Widget _buildThemeButton(String label, String value, bool enabled) {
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
                  enabled
                      ? label
                      : (LocaleHelper.isArabic
                            ? '$label (قريباً)'
                            : '$label (Soon)'),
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

  Widget _buildSupportSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('💰', 'SUPPORT'),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _showDonateDialog,
            icon: const Icon(Icons.attach_money_sharp),
            label: const Text('Donate'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.secondaryGold,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showDonateDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppConstants.backgroundDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          '🤲 Support Hisn',
          style: TextStyle(color: AppConstants.textPrimary),
        ),
        content: const Text(
          'Donation feature coming soon!\n\nYour support helps us add more content and features.',
          style: TextStyle(color: AppConstants.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Widget _buildOtherSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('📋', 'OTHER'),
        _buildListTile(
          '🔄 Reset All Data',
          Icons.chevron_right,
          _showResetDialog,
        ),
        _buildListTile(
          '📄 Privacy Policy',
          Icons.chevron_right,
          () => _showInfoDialog('Privacy Policy', 'Coming soon'),
        ),
        _buildListTile('ℹ️ About Hesn', Icons.chevron_right, _showAboutDialog),
      ],
    );
  }

  Widget _buildListTile(String title, IconData trailing, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Builder(
        builder: (context) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: isDark
                  ? AppConstants.overlayLight
                  : AppConstants.overlayDark,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    color: Theme.of(context).textTheme.bodyLarge?.color,
                  ),
                ),
                const Spacer(),
                Icon(
                  trailing,
                  color: Theme.of(context).textTheme.bodySmall?.color,
                  size: 20,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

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

  void _showResetDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppConstants.backgroundDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          '⚠️ Reset All Data?',
          style: TextStyle(color: AppConstants.textPrimary),
        ),
        content: const Text(
          'This will delete all your statistics, settings, and blocked apps. This action cannot be undone.',
          style: TextStyle(color: AppConstants.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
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
            child: const Text('Reset'),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog() {
    _showInfoDialog(
      'About Hesn',
      'Hesn (حصن) - Your Spiritual Fortress\n\nVersion 1.0.0\n\nAn Islamic productivity app designed to help you build better digital habits through Quran and Supplications.\n\nBuilt with ❤️ and تقوى',
    );
  }

  void _showInfoDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppConstants.backgroundDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: const TextStyle(color: AppConstants.textPrimary),
        ),
        content: Text(
          content,
          style: const TextStyle(color: AppConstants.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}
