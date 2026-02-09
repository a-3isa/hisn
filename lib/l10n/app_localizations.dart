import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @onboardingSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onboardingSkip;

  /// No description provided for @onboardingBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get onboardingBack;

  /// No description provided for @onboardingNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// No description provided for @onboardingGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get onboardingGetStarted;

  /// No description provided for @onboarding1Headline.
  ///
  /// In en, this message translates to:
  /// **'Your Spiritual Fortress'**
  String get onboarding1Headline;

  /// No description provided for @onboarding1Body.
  ///
  /// In en, this message translates to:
  /// **'Hisn turns screen time into remembrance. When you open apps you mark as distracting, a verse or dhikr appears—read it, then continue or open the app.'**
  String get onboarding1Body;

  /// No description provided for @onboarding1Arabic.
  ///
  /// In en, this message translates to:
  /// **'حصنك الروحي'**
  String get onboarding1Arabic;

  /// No description provided for @onboarding2Headline.
  ///
  /// In en, this message translates to:
  /// **'How It Works'**
  String get onboarding2Headline;

  /// No description provided for @onboarding2Body.
  ///
  /// In en, this message translates to:
  /// **'Choose which apps trigger the reminder (e.g. social, games). Open one and a verse or adhkar appears over the app. Swipe to dismiss or tap \"Keep Reading\" to open Hesn at that verse.'**
  String get onboarding2Body;

  /// No description provided for @onboarding2Arabic.
  ///
  /// In en, this message translates to:
  /// **'كيف يعمل'**
  String get onboarding2Arabic;

  /// No description provided for @onboarding3Headline.
  ///
  /// In en, this message translates to:
  /// **'Quran & Tilawat'**
  String get onboarding3Headline;

  /// No description provided for @onboarding3Body.
  ///
  /// In en, this message translates to:
  /// **'Full Quran with sound recitation (tilawat), last-read ayah, and progress tracking.'**
  String get onboarding3Body;

  /// No description provided for @onboarding3Arabic.
  ///
  /// In en, this message translates to:
  /// **'القرآن والتلاوة'**
  String get onboarding3Arabic;

  /// No description provided for @onboarding4Headline.
  ///
  /// In en, this message translates to:
  /// **'Adhkar, Adhan & Prayer'**
  String get onboarding4Headline;

  /// No description provided for @onboarding4Body.
  ///
  /// In en, this message translates to:
  /// **'Hisnul Muslim adhkar, adhan, prayer times, and bookmarks.'**
  String get onboarding4Body;

  /// No description provided for @onboarding4Arabic.
  ///
  /// In en, this message translates to:
  /// **'الأذكار والأذان والصلاة'**
  String get onboarding4Arabic;

  /// No description provided for @onboarding5Headline.
  ///
  /// In en, this message translates to:
  /// **'Enable Reminders'**
  String get onboarding5Headline;

  /// No description provided for @onboarding5Body.
  ///
  /// In en, this message translates to:
  /// **'Allow overlay and usage access so Hesn can show you a verse or dhikr when you open those apps. Optional: notifications and location for prayer times.'**
  String get onboarding5Body;

  /// No description provided for @onboarding5Arabic.
  ///
  /// In en, this message translates to:
  /// **'فعّل التذكير'**
  String get onboarding5Arabic;

  /// No description provided for @permissionOverlay.
  ///
  /// In en, this message translates to:
  /// **'1. Allow Overlay'**
  String get permissionOverlay;

  /// No description provided for @permissionOverlaySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show lock screen over apps'**
  String get permissionOverlaySubtitle;

  /// No description provided for @permissionUsage.
  ///
  /// In en, this message translates to:
  /// **'2. Usage Access'**
  String get permissionUsage;

  /// No description provided for @permissionUsageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Detect when apps open'**
  String get permissionUsageSubtitle;

  /// No description provided for @permissionNotification.
  ///
  /// In en, this message translates to:
  /// **'3. Notifications'**
  String get permissionNotification;

  /// No description provided for @permissionNotificationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep protection active'**
  String get permissionNotificationSubtitle;

  /// No description provided for @permissionLocation.
  ///
  /// In en, this message translates to:
  /// **'4. Location'**
  String get permissionLocation;

  /// No description provided for @permissionLocationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Calculate accurate prayer times'**
  String get permissionLocationSubtitle;

  /// No description provided for @permissionAccessibility.
  ///
  /// In en, this message translates to:
  /// **'5. Accessibility Service'**
  String get permissionAccessibility;

  /// No description provided for @permissionAccessibilitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Required for smart hiding'**
  String get permissionAccessibilitySubtitle;

  /// No description provided for @adhkar.
  ///
  /// In en, this message translates to:
  /// **'Adhkar'**
  String get adhkar;

  /// No description provided for @morningAdhkar.
  ///
  /// In en, this message translates to:
  /// **'Morning Remembrance'**
  String get morningAdhkar;

  /// No description provided for @eveningAdhkar.
  ///
  /// In en, this message translates to:
  /// **'Evening Remembrance'**
  String get eveningAdhkar;

  /// No description provided for @afterPrayer.
  ///
  /// In en, this message translates to:
  /// **'After Prayer'**
  String get afterPrayer;

  /// No description provided for @beforeSleep.
  ///
  /// In en, this message translates to:
  /// **'Before Sleep'**
  String get beforeSleep;

  /// No description provided for @counter.
  ///
  /// In en, this message translates to:
  /// **'Counter'**
  String get counter;

  /// No description provided for @tasksCompleted.
  ///
  /// In en, this message translates to:
  /// **'Tasks Completed'**
  String get tasksCompleted;

  /// No description provided for @resetCounters.
  ///
  /// In en, this message translates to:
  /// **'Reset Counters'**
  String get resetCounters;

  /// No description provided for @quickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick Actions'**
  String get quickActions;

  /// No description provided for @settingsFrequencyTitle.
  ///
  /// In en, this message translates to:
  /// **'INTERRUPTION FREQUENCY'**
  String get settingsFrequencyTitle;

  /// No description provided for @frequencyAlways.
  ///
  /// In en, this message translates to:
  /// **'Always (Every time)'**
  String get frequencyAlways;

  /// No description provided for @frequencyEvery10Min.
  ///
  /// In en, this message translates to:
  /// **'Every 10 minutes'**
  String get frequencyEvery10Min;

  /// No description provided for @frequencyEvery20Min.
  ///
  /// In en, this message translates to:
  /// **'Every 20 minutes'**
  String get frequencyEvery20Min;

  /// No description provided for @frequencyEvery30Min.
  ///
  /// In en, this message translates to:
  /// **'Every 30 minutes'**
  String get frequencyEvery30Min;

  /// No description provided for @frequencyEvery60Min.
  ///
  /// In en, this message translates to:
  /// **'Every 60 minutes'**
  String get frequencyEvery60Min;

  /// No description provided for @frequencyStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active on every app open'**
  String get frequencyStatusActive;

  /// No description provided for @frequencyStatusNextTrigger.
  ///
  /// In en, this message translates to:
  /// **'Next app open will trigger content'**
  String get frequencyStatusNextTrigger;

  /// No description provided for @frequencyStatusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready for next interruption'**
  String get frequencyStatusReady;

  /// No description provided for @frequencyStatusCountdown.
  ///
  /// In en, this message translates to:
  /// **'Next interruption in ~{minutes} min'**
  String frequencyStatusCountdown(int minutes);

  /// No description provided for @languageArabic.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get languageArabic;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @contentNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'CONTENT NOTIFICATION'**
  String get contentNotificationTitle;

  /// No description provided for @contentNotificationOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get contentNotificationOff;

  /// No description provided for @contentNotification30Min.
  ///
  /// In en, this message translates to:
  /// **'Every 30 minutes'**
  String get contentNotification30Min;

  /// No description provided for @contentNotification60Min.
  ///
  /// In en, this message translates to:
  /// **'Every 1 hour'**
  String get contentNotification60Min;

  /// No description provided for @contentNotification120Min.
  ///
  /// In en, this message translates to:
  /// **'Every 2 hours'**
  String get contentNotification120Min;

  /// No description provided for @contentNotificationHint.
  ///
  /// In en, this message translates to:
  /// **'Show a verse or dhikr in a notification when you haven\'t opened a blocked app for this long. Only one at a time—dismiss (tap or swipe) to allow the next.'**
  String get contentNotificationHint;

  /// No description provided for @adhanSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'ADHAN'**
  String get adhanSectionTitle;

  /// No description provided for @adhanMuteLabel.
  ///
  /// In en, this message translates to:
  /// **'Mute adhan sound'**
  String get adhanMuteLabel;

  /// No description provided for @adhanMuteHint.
  ///
  /// In en, this message translates to:
  /// **'Show prayer time notification without playing adhan audio'**
  String get adhanMuteHint;

  /// No description provided for @adhanVibrateLabel.
  ///
  /// In en, this message translates to:
  /// **'Vibrate for adhan'**
  String get adhanVibrateLabel;

  /// No description provided for @adhanVibrateHint.
  ///
  /// In en, this message translates to:
  /// **'Vibrate when adhan notification is shown'**
  String get adhanVibrateHint;

  /// No description provided for @showOverlayDuringUsageLabel.
  ///
  /// In en, this message translates to:
  /// **'Show overlay during app usage'**
  String get showOverlayDuringUsageLabel;

  /// No description provided for @showOverlayDuringUsageHint.
  ///
  /// In en, this message translates to:
  /// **'Show the overlay again while you stay in the blocked app, using the same interval above (e.g. every 10 min)'**
  String get showOverlayDuringUsageHint;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
