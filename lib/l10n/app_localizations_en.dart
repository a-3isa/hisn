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
  String get onboarding1Headline => 'Let\'s Build a New Habit';

  @override
  String get onboarding1Body =>
      'Make every time you hold your phone a chance to remember Allah, filling your day with peace.';

  @override
  String get onboarding1Arabic => 'دعنا نبني عادة جديدة';

  @override
  String get onboarding2Headline => 'We Are Here to Remind';

  @override
  String get onboarding2Body =>
      'Simple interface: Read to gain reward, or continue slightly. The goal is keeping your heart connected.';

  @override
  String get onboarding2Arabic => 'نحن هنا للتذكير';

  @override
  String get onboarding3Headline => 'We Grow With You';

  @override
  String get onboarding3Body =>
      'Consistency is key. Start with small steps to strengthen your connection with Allah.';

  @override
  String get onboarding3Arabic => 'ننمو معك';

  @override
  String get onboarding4Headline => 'Enable Protection';

  @override
  String get onboarding4Body =>
      'Grant permissions to let Hesn protect you when you open distracting apps.';

  @override
  String get onboarding4Arabic => 'فعّل الحماية';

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
}
