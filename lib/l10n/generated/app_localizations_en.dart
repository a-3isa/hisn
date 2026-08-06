// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingBack => 'Back';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingGetStarted => 'Get Started';

  @override
  String get onboarding1Headline => 'Your Spiritual Fortress';

  @override
  String get onboarding1Body =>
      'Hisn turns screen time into remembrance. When you open apps you mark as distracting, a verse or dhikr appears—read it, then continue or open the app.';

  @override
  String get onboarding1Arabic => 'حصنك الروحي';

  @override
  String get onboarding2Headline => 'How It Works';

  @override
  String get onboarding2Body =>
      'Choose which apps trigger the reminder (e.g. social, games). Open one and a verse or adhkar appears over the app. Swipe to dismiss or tap \"Keep Reading\" to open Hesn at that verse.';

  @override
  String get onboarding2Arabic => 'كيف يعمل';

  @override
  String get onboarding3Headline => 'Quran & Tilawat';

  @override
  String get onboarding3Body =>
      'Full Quran with sound recitation (tilawat), last-read ayah, and progress tracking.';

  @override
  String get onboarding3Arabic => 'القرآن والتلاوة';

  @override
  String get onboarding4Headline => 'Adhkar, Adhan & Prayer';

  @override
  String get onboarding4Body =>
      'Hisnul Muslim adhkar, adhan, prayer times, and bookmarks.';

  @override
  String get onboarding4Arabic => 'الأذكار والأذان والصلاة';

  @override
  String get onboarding5Headline => 'Enable Reminders';

  @override
  String get onboarding5Body =>
      'Allow overlay and usage access so Hesn can show you a verse or dhikr when you open those apps. Optional: notifications and location for prayer times.';

  @override
  String get onboarding5Arabic => 'فعّل التذكير';

  @override
  String get permissionOverlay => '1. Allow Overlay';

  @override
  String get permissionOverlaySubtitle => 'Show lock screen over apps';

  @override
  String get permissionUsage => '2. Usage Access';

  @override
  String get permissionUsageSubtitle => 'Detect when apps open';

  @override
  String get permissionNotification => '3. Notifications';

  @override
  String get permissionNotificationSubtitle => 'Keep protection active';

  @override
  String get permissionLocation => '4. Location';

  @override
  String get permissionLocationSubtitle => 'Calculate accurate prayer times';

  @override
  String get permissionAccessibility => '5. Accessibility Service';

  @override
  String get permissionAccessibilitySubtitle => 'Required for smart hiding';

  @override
  String get adhkar => 'Adhkar';

  @override
  String get morningAdhkar => 'Morning Remembrance';

  @override
  String get eveningAdhkar => 'Evening Remembrance';

  @override
  String get afterPrayer => 'After Prayer';

  @override
  String get beforeSleep => 'Before Sleep';

  @override
  String get counter => 'Counter';

  @override
  String get tasksCompleted => 'Tasks Completed';

  @override
  String get resetCounters => 'Reset Counters';

  @override
  String get quickActions => 'Quick Actions';

  @override
  String get settingsFrequencyTitle => 'INTERRUPTION FREQUENCY';

  @override
  String get frequencyAlways => 'Always (Every time)';

  @override
  String get frequencyEvery10Min => 'Every 10 minutes';

  @override
  String get frequencyEvery20Min => 'Every 20 minutes';

  @override
  String get frequencyEvery30Min => 'Every 30 minutes';

  @override
  String get frequencyEvery60Min => 'Every 60 minutes';

  @override
  String get frequencyStatusActive => 'Active on every app open';

  @override
  String get frequencyStatusNextTrigger => 'Next app open will trigger content';

  @override
  String get frequencyStatusReady => 'Ready for next interruption';

  @override
  String frequencyStatusCountdown(int minutes) {
    return 'Next interruption in ~$minutes min';
  }

  @override
  String get languageArabic => 'Arabic';

  @override
  String get languageEnglish => 'English';

  @override
  String get contentNotificationTitle => 'CONTENT NOTIFICATION';

  @override
  String get contentNotificationOff => 'Off';

  @override
  String get contentNotification30Min => 'Every 30 minutes';

  @override
  String get contentNotification60Min => 'Every 1 hour';

  @override
  String get contentNotification120Min => 'Every 2 hours';

  @override
  String get contentNotificationHint =>
      'Show a verse or dhikr in a notification when you haven\'t opened a blocked app for this long. Only one at a time—dismiss (tap or swipe) to allow the next.';

  @override
  String get adhanSectionTitle => 'ADHAN';

  @override
  String get adhanMuteLabel => 'Mute adhan sound';

  @override
  String get adhanMuteHint =>
      'Show prayer time notification without playing adhan audio';

  @override
  String get adhanVibrateLabel => 'Vibrate for adhan';

  @override
  String get adhanVibrateHint => 'Vibrate when adhan notification is shown';

  @override
  String get prayerTrackingLabel => 'Track prayer times';

  @override
  String get prayerTrackingHint =>
      'Calculate prayer times based on your location';

  @override
  String get prayerTrackingLocationNotSet =>
      '⚠ Location not set — tap to set up';

  @override
  String get prayerTrackingLocationRequiredTitle => '📍 Location Required';

  @override
  String get prayerTrackingLocationRequiredBody =>
      'To calculate accurate prayer times, Hisn needs your location. Prayer tracking will stay off until location is set.';

  @override
  String get prayerTrackingEnableLocation => 'Enable Location';

  @override
  String get prayerTrackingNotNow => 'Not Now';

  @override
  String get prayerTrackingPermissionDenied =>
      'Location permission denied. Prayer tracking remains off.';

  @override
  String get prayerTrackingLocationFetchFailed =>
      'Couldn\'t determine your location. Prayer tracking remains off.';

  @override
  String get prayerTrackingLocationHint =>
      'Exact GPS is preferred. If unavailable, an approximate internet-based location will be used.';

  @override
  String get prayerTrackingEstimatedEnabled =>
      'Prayer tracking enabled using approximate location.';

  @override
  String get prayerTrackingEstimatedFailed =>
      'Couldn\'t get any location. Prayer tracking remains off.';

  @override
  String get prayerTrackingEstimatedBadge => 'Approximate location';

  @override
  String get prayerCalcMethodLabel => 'Calculation Method';

  @override
  String get prayerCalcMethodHint =>
      'Select the method used to calculate prayer times for your region';

  @override
  String get prayerMadhabLabel => 'Asr Calculation (Madhab)';

  @override
  String get prayerMadhabHint =>
      'Shafi\'i/Maliki/Hanbali: earlier Asr. Hanafi: later Asr.';

  @override
  String get prayerHighLatRuleLabel => 'High Latitude Rule';

  @override
  String get prayerHighLatRuleHint =>
      'Applies to regions above ~48°N (Europe, Canada, Russia, etc.)';

  @override
  String get prayerWidgetRefreshFailed =>
      'Could not update prayer times. Check location in settings.';

  @override
  String get prayerWidgetRefreshLocationUnavailable =>
      'Location unavailable. Using stored location or set location in settings.';

  @override
  String get overlayDisplayDurationTitle => 'Close the reminder automatically';

  @override
  String get overlayDisplayDurationManual => 'Keep it until I close it';

  @override
  String overlayDisplayDurationSeconds(int seconds) {
    return 'After $seconds seconds';
  }

  @override
  String get overlayEnabledLabel => 'Enable reminder overlay';

  @override
  String get overlayEnabledHint =>
      'Turn off to stop the reminder screen from appearing over blocked apps. Prayer times and notifications keep working.';

  @override
  String get showOverlayDuringUsageLabel => 'Show overlay during app usage';

  @override
  String get showOverlayDuringUsageHint =>
      'Show the overlay again while you stay in the blocked app, using the same interval above (e.g. every 10 min)';

  @override
  String get settingsTitle => 'Settings';

  @override
  String minutesShort(int minutes) {
    return '$minutes min';
  }

  @override
  String get requiredPermissions => 'Required Permissions';

  @override
  String get usageAccessLabel => 'Usage Access';

  @override
  String get usageAccessHint => 'To detect which apps are opened';

  @override
  String get overlayPermissionLabel => 'Display Over Apps';

  @override
  String get overlayPermissionHint => 'To show reminder overlay';

  @override
  String get notificationPermissionLabel => 'Notifications';

  @override
  String get notificationPermissionHint => 'For prayer time notifications';

  @override
  String get locationPermissionLabel => 'Location';

  @override
  String get locationPermissionHint => 'For accurate prayer times';

  @override
  String get permissionGranted => 'OK';

  @override
  String get permissionFix => 'FIX';

  @override
  String get languageSectionTitle => 'LANGUAGE';

  @override
  String get themeSectionTitle => 'THEME';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeLight => 'Light';

  @override
  String get themeAuto => 'Auto';

  @override
  String get comingSoon => 'Soon';

  @override
  String get supportSectionTitle => 'SUPPORT';

  @override
  String get donationDescription =>
      'Support the developer to keep the app free and ad-free.';

  @override
  String get donateButtonLabel => 'Buy me a coffee';

  @override
  String get otherSectionTitle => 'OTHER';

  @override
  String get resetAllDataLabel => 'Reset All Data';

  @override
  String get clearAllDataButton => 'Clear All Data';

  @override
  String get allDataClearedSuccess => 'All data cleared successfully';

  @override
  String errorClearingData(String error) {
    return 'Error clearing data: $error';
  }

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get helpAndFaq => 'Help & FAQ';

  @override
  String get helpAndFaqSubtitle => 'Get help and answers to common questions';

  @override
  String get aboutHesn => 'About Hesn';

  @override
  String get exportData => 'Export Data';

  @override
  String get exportDataSubtitle => 'Download your app data as JSON';

  @override
  String get cancel => 'Cancel';

  @override
  String get reset => 'Reset';

  @override
  String get delete => 'Delete';

  @override
  String get warning => 'Warning';

  @override
  String get resetDataConfirmationTitle => 'Reset All Data?';

  @override
  String get resetDataConfirmationContent =>
      'This will delete all your statistics, settings, and blocked apps. This action cannot be undone.';

  @override
  String get clearDataConfirmationTitle => 'Clear All Data?';

  @override
  String get clearDataConfirmationContent =>
      'This will delete all your app data including:\n• Settings\n• Statistics\n• Bookmarks\n• Blocked apps\n• Prayer records\n\nThis action cannot be undone.';

  @override
  String get homeTagline =>
      'Building your spiritual fortress, one choice at a time';

  @override
  String get aboutHesnContent =>
      'Hesn (حصن) - Your Spiritual Fortress\n\nVersion 1.0.0\n\nAn Islamic productivity app designed to help you build better digital habits through Quran and Supplications.\n\nBuilt with ❤️ and تقوى';

  @override
  String get privacyPolicyContent =>
      'Your privacy is important to us. All data is stored locally on your device. We do not collect or transmit any personal information.\n\nThe app requires permissions to:\n• Monitor app usage (to detect blocked apps)\n• Display overlays (to show content)\n• Access location (for accurate prayer times)\n• Send notifications (for prayer reminders)\n\nAll data remains on your device and is never shared.';

  @override
  String get exportedDataTitle => 'Exported Data';

  @override
  String exportedDataContent(String json) {
    return 'Your data has been exported:\n\n$json...';
  }

  @override
  String errorExportingData(String error) {
    return 'Error exporting data: $error';
  }

  @override
  String get ok => 'OK';

  @override
  String get privacyAndData => 'Privacy & Data';

  @override
  String get privacyPolicySubtitle => 'View our privacy policy';

  @override
  String get clearDataSubtitle => 'Delete all app data and reset to defaults';

  @override
  String get restoreHiddenSections => 'Restore Hidden Sections';

  @override
  String get helpTopic1Title => 'How do overlays work?';

  @override
  String get helpTopic1Content =>
      'Overlays appear when you open a blocked app. They show a verse or dhikr that you can read. Swipe down to dismiss and continue using the app, or tap \"Keep Reading\" to open Hesn at that content.';

  @override
  String get helpTopic2Title => 'How to block apps?';

  @override
  String get helpTopic2Content =>
      'Go to Settings > Blocked Apps and select the apps you want to block. When you open these apps, an overlay will appear with content.';

  @override
  String get helpTopic3Title => 'Why isn\'t the overlay appearing?';

  @override
  String get helpTopic3Content =>
      'Make sure you have:\n1. Granted Usage Access permission\n2. Granted Overlay permission\n3. Selected at least one blocked app\n4. The monitoring service is running\n\nCheck Settings > Permissions to verify all permissions are granted.';

  @override
  String get helpTopic4Title => 'How does content scheduling work?';

  @override
  String get helpTopic4Content =>
      'The app automatically schedules content for overlays. It alternates between Quran verses and adhkar (remembrances), following your reading progress. Content advances each time you see an overlay.';

  @override
  String get helpTopic5Title => 'How to use prayer times?';

  @override
  String get helpTopic5Content =>
      'Prayer times are calculated based on your location. Make sure Location permission is granted. You can mark prayers as completed in the overlay or in the app. Prayer notifications will remind you at prayer times.';

  @override
  String get helpTopic6Title => 'What are content notifications?';

  @override
  String get helpTopic6Content =>
      'Content notifications show verses or adhkar when you haven\'t opened a blocked app for a certain time. This helps you stay connected even when not using blocked apps. You can configure the interval in Settings.';

  @override
  String get helpTopic7Title => 'How to reset counters?';

  @override
  String get helpTopic7Content =>
      'Adhkar counters can be reset from the Adhkar screen. Tap the reset button to start counting from zero again.';

  @override
  String get helpTopic8Title => 'How to bookmark verses?';

  @override
  String get helpTopic8Content =>
      'While reading Quran, tap the bookmark icon to save a verse. Access your bookmarks from the Bookmarks screen in the main menu.';

  @override
  String get contentTypeSectionTitle => 'CONTENT TYPE';

  @override
  String get contentTypeQuran => 'Quran only';

  @override
  String get contentTypeAdhkar => 'Adhkar only';

  @override
  String get contentTypeBoth => 'Both (Quran & Adhkar)';

  @override
  String get contentTypeHint =>
      'Choose what content to show in overlays and notifications';

  @override
  String get startupErrorTitle => 'Unable to Start App';

  @override
  String get startupRetry => 'Retry';

  @override
  String get startupRetrying => 'Retrying...';

  @override
  String get startupClearDataRetry => 'Clear Data & Retry';

  @override
  String get startupClearDataRetryTitle => 'Clear Data & Retry?';

  @override
  String get startupClearDataRetryContent =>
      'This will delete all app data (settings, statistics, bookmarks, blocked apps) and try again. You will need to complete setup again. Use this only if Retry keeps failing.';

  @override
  String get startupErrorDatabase =>
      'Unable to load app data. Please try again. If the problem persists, try restarting your device.';

  @override
  String get startupErrorStorage =>
      'Unable to access app storage. Please check your device storage and try again.';

  @override
  String get startupErrorPermission =>
      'App needs permission to function properly. Please grant required permissions in settings.';

  @override
  String get startupErrorNetwork =>
      'Connection issue detected. Please check your internet connection and try again.';

  @override
  String get startupErrorGeneric =>
      'An error occurred while starting the app. Please try again. If the problem continues, try restarting the app or your device.';

  @override
  String get markedAsLastRead => 'Marked as last read';

  @override
  String get bookmarkRemoved => 'Bookmark removed';

  @override
  String get copiedToClipboard => 'Copied to clipboard';

  @override
  String get settingsTestNotificationIn3s => 'Test notification (in 3s)';

  @override
  String get settingsContentNotificationIn3s =>
      'Content notification in 3 seconds';

  @override
  String settingsFailedWithError(String error) {
    return 'Failed: $error';
  }

  @override
  String get settingsBatteryGuide => 'Battery & Auto-start Guide';

  @override
  String get settingsBatteryGuideTitle => 'Keep Hisn alive in background';

  @override
  String get settingsBatteryGuideBody =>
      '1. Disable battery optimization for Hisn.\n2. Enable auto-start on your OEM settings.\n3. Keep notifications allowed.\n4. Open the app once after reboot/update.';

  @override
  String get settingsBatterySettings => 'Battery Settings';

  @override
  String get settingsAutoStart => 'Auto-start';

  @override
  String get settingsWhitelistHisn => 'Whitelist Hisn';

  @override
  String get reviewPromptTitle => 'Enjoying Hisn?';

  @override
  String get reviewPromptMessage =>
      'If Hisn helps you remember Allah, a quick rating would mean a lot to us.';

  @override
  String get reviewPromptRate => 'Rate on Store';

  @override
  String get reviewPromptLater => 'Maybe Later';

  @override
  String get appSelectionSelectAll => 'Select all';

  @override
  String get appSelectionDeselectAll => 'Deselect all';

  @override
  String get quranTabSurahs => 'Surahs';

  @override
  String get quranTabPages => 'Pages';

  @override
  String get quranTabJuz => 'Juz';

  @override
  String quranPageLabel(int number) {
    return 'Page $number';
  }

  @override
  String quranJuzLabel(int number) {
    return 'Juz $number';
  }

  @override
  String quranHizbLabel(int number) {
    return 'Hizb $number';
  }

  @override
  String quranRubLabel(String quarter) {
    return '$quarter';
  }
}
