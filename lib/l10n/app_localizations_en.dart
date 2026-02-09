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
  String get showOverlayDuringUsageLabel => 'Show overlay during app usage';

  @override
  String get showOverlayDuringUsageHint =>
      'Show the overlay again while you stay in the blocked app, using the same interval above (e.g. every 10 min)';
}
