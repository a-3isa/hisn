// lib/screens/settings_screen.dart
// Settings screen for app configuration

import 'package:flutter/material.dart';

import '../utils/constants.dart';
import '../models/app_settings.dart';
import '../services/services.dart';
import 'statistics_screen.dart';

/// SettingsScreen allows users to configure the app behavior.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late AppSettings _settings;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  void _loadSettings() {
    setState(() {
      _settings = StorageService.loadSettings();
      _isLoading = false;
    });
  }

  Future<void> _saveSettings() async {
    await StorageService.saveSettings(_settings);
    // Update frequency manager with new limit
    FrequencyManager().updateDailyLimit(_settings.dailyInterruptionLimit);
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
      return const Scaffold(
        backgroundColor: AppConstants.backgroundDark,
        body: Center(
          child: CircularProgressIndicator(color: AppConstants.primaryGreen),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      appBar: AppBar(
        backgroundColor: AppConstants.backgroundDark,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Settings',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildFrequencySection(),
          const SizedBox(height: 24),
          _buildDisplaySection(),
          const SizedBox(height: 24),
          _buildContentSection(),
          const SizedBox(height: 24),
          _buildLanguageSection(),
          const SizedBox(height: 24),
          _buildThemeSection(),
          const SizedBox(height: 24),
          _buildSmartFeaturesSection(),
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
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppConstants.textSecondary,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildFrequencySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('⚙️', 'INTERRUPTION FREQUENCY'),
        _buildRadioOption(
          'Every time',
          _settings.dailyInterruptionLimit == 0,
          () => _updateSettings((s) => s.copyWith(dailyInterruptionLimit: 0)),
        ),
        _buildRadioOption(
          '3 times per day',
          _settings.dailyInterruptionLimit == 3,
          () => _updateSettings((s) => s.copyWith(dailyInterruptionLimit: 3)),
        ),
        _buildRadioOption(
          '5 times per day',
          _settings.dailyInterruptionLimit == 5,
          () => _updateSettings((s) => s.copyWith(dailyInterruptionLimit: 5)),
        ),
        _buildRadioOption(
          '10 times per day',
          _settings.dailyInterruptionLimit == 10,
          () => _updateSettings((s) => s.copyWith(dailyInterruptionLimit: 10)),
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
              Text(
                FrequencyManager().statusMessage,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: AppConstants.primaryGreen,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDisplaySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('⏱️', 'DISPLAY DURATION'),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppConstants.overlayLight,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Show content for',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      color: AppConstants.textSecondary,
                    ),
                  ),
                  Text(
                    '${_settings.displayDuration} seconds',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppConstants.secondaryGold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: AppConstants.primaryGreen,
                  inactiveTrackColor: AppConstants.overlayMedium,
                  thumbColor: AppConstants.primaryGreen,
                ),
                child: Slider(
                  value: _settings.displayDuration.toDouble(),
                  min: 3,
                  max: 15,
                  divisions: 12,
                  onChanged: (value) {
                    _updateSettings(
                      (s) => s.copyWith(displayDuration: value.round()),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const [
                  Text(
                    '3s',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppConstants.textSecondary,
                    ),
                  ),
                  Text(
                    '15s',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppConstants.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildContentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('📚', 'CONTENT PREFERENCES'),
        _buildCheckboxOption('📖 Quran verses', _settings.isQuranEnabled, (
          value,
        ) {
          if (value || _countEnabled() > 1) {
            _updateSettings((s) {
              final prefs = List<String>.from(s.contentPreferences);
              if (value) {
                if (!prefs.contains('quran')) prefs.add('quran');
              } else {
                prefs.remove('quran');
              }
              return s.copyWith(contentPreferences: prefs);
            });
          }
        }),
        _buildCheckboxOption('📿 Hadith', _settings.isHadithEnabled, (value) {
          if (value || _countEnabled() > 1) {
            _updateSettings((s) {
              final prefs = List<String>.from(s.contentPreferences);
              if (value) {
                if (!prefs.contains('hadith')) prefs.add('hadith');
              } else {
                prefs.remove('hadith');
              }
              return s.copyWith(contentPreferences: prefs);
            });
          }
        }),
        _buildCheckboxOption('💭 Wisdom quotes', _settings.isWisdomEnabled, (
          value,
        ) {
          if (value || _countEnabled() > 1) {
            _updateSettings((s) {
              final prefs = List<String>.from(s.contentPreferences);
              if (value) {
                if (!prefs.contains('wisdom')) prefs.add('wisdom');
              } else {
                prefs.remove('wisdom');
              }
              return s.copyWith(contentPreferences: prefs);
            });
          }
        }),
      ],
    );
  }

  int _countEnabled() {
    int count = 0;
    if (_settings.isQuranEnabled) count++;
    if (_settings.isHadithEnabled) count++;
    if (_settings.isWisdomEnabled) count++;
    return count;
  }

  Widget _buildLanguageSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('🌍', 'LANGUAGE'),
        _buildRadioOption(
          'Arabic + English',
          _settings.language == 'ar_en',
          () => _updateSettings((s) => s.copyWith(language: 'ar_en')),
        ),
        _buildRadioOption(
          'Arabic only',
          _settings.language == 'ar',
          () => _updateSettings((s) => s.copyWith(language: 'ar')),
        ),
        _buildRadioOption(
          'English only',
          _settings.language == 'en',
          () => _updateSettings((s) => s.copyWith(language: 'en')),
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
            _buildThemeButton('Light', 'light', false),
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
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: isSelected
                ? AppConstants.primaryGreen
                : AppConstants.overlayLight,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              enabled ? label : '$label (Soon)',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: isSelected
                    ? Colors.white
                    : enabled
                    ? AppConstants.textSecondary
                    : AppConstants.textSecondary.withValues(alpha: 0.5),
                fontWeight: isSelected ? FontWeight.w600 : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSmartFeaturesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('🕌', 'SMART FEATURES'),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppConstants.overlayLight,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'Smart Timing',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Match content to time of day',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _settings.smartTiming,
                onChanged: (value) {
                  _updateSettings((s) => s.copyWith(smartTiming: value));
                },
                activeTrackColor: AppConstants.primaryGreen,
                inactiveTrackColor: AppConstants.overlayMedium,
              ),
            ],
          ),
        ),
      ],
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
            icon: const Text('🤲', style: TextStyle(fontSize: 18)),
            label: const Text('Donate (Sadaqah)'),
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
          '🤲 Support Hesn',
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
          '📊 View Statistics',
          Icons.chevron_right,
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const StatisticsScreen()),
          ),
        ),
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
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: AppConstants.overlayLight,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                color: AppConstants.textPrimary,
              ),
            ),
            const Spacer(),
            Icon(trailing, color: AppConstants.textSecondary, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildRadioOption(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: AppConstants.overlayLight,
          borderRadius: BorderRadius.circular(12),
          border: isSelected
              ? Border.all(color: AppConstants.primaryGreen, width: 2)
              : null,
        ),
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
                      : AppConstants.textSecondary,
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
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                color: AppConstants.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCheckboxOption(
    String label,
    bool isChecked,
    ValueChanged<bool> onChanged,
  ) {
    return GestureDetector(
      onTap: () => onChanged(!isChecked),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: AppConstants.overlayLight,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 15,
                  color: AppConstants.textPrimary,
                ),
              ),
            ),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: isChecked
                    ? AppConstants.primaryGreen
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isChecked
                      ? AppConstants.primaryGreen
                      : AppConstants.textSecondary,
                  width: 2,
                ),
              ),
              child: isChecked
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
          ],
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
      'Hesn (حصن) - Your Spiritual Fortress\n\nVersion 1.0.0\n\nAn Islamic productivity app designed to help you build better digital habits through Quran, Hadith, and Wisdom.\n\nBuilt with ❤️ and تقوى',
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
