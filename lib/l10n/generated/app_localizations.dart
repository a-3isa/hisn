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
/// import 'generated/app_localizations.dart';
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

  /// No description provided for @prayerTrackingLabel.
  ///
  /// In en, this message translates to:
  /// **'Track prayer times'**
  String get prayerTrackingLabel;

  /// No description provided for @prayerTrackingHint.
  ///
  /// In en, this message translates to:
  /// **'Calculate prayer times based on your location'**
  String get prayerTrackingHint;

  /// No description provided for @prayerTrackingLocationNotSet.
  ///
  /// In en, this message translates to:
  /// **'⚠ Location not set — tap to set up'**
  String get prayerTrackingLocationNotSet;

  /// No description provided for @prayerTrackingLocationRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'📍 Location Required'**
  String get prayerTrackingLocationRequiredTitle;

  /// No description provided for @prayerTrackingLocationRequiredBody.
  ///
  /// In en, this message translates to:
  /// **'To calculate accurate prayer times, Hisn needs your location. Prayer tracking will stay off until location is set.'**
  String get prayerTrackingLocationRequiredBody;

  /// No description provided for @prayerTrackingEnableLocation.
  ///
  /// In en, this message translates to:
  /// **'Enable Location'**
  String get prayerTrackingEnableLocation;

  /// No description provided for @prayerTrackingNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not Now'**
  String get prayerTrackingNotNow;

  /// No description provided for @prayerTrackingPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Location permission denied. Prayer tracking remains off.'**
  String get prayerTrackingPermissionDenied;

  /// No description provided for @prayerTrackingLocationFetchFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t determine your location. Prayer tracking remains off.'**
  String get prayerTrackingLocationFetchFailed;

  /// No description provided for @prayerTrackingLocationHint.
  ///
  /// In en, this message translates to:
  /// **'Exact GPS is preferred. If unavailable, an approximate internet-based location will be used.'**
  String get prayerTrackingLocationHint;

  /// No description provided for @prayerTrackingEstimatedEnabled.
  ///
  /// In en, this message translates to:
  /// **'Prayer tracking enabled using approximate location.'**
  String get prayerTrackingEstimatedEnabled;

  /// No description provided for @prayerTrackingEstimatedFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get any location. Prayer tracking remains off.'**
  String get prayerTrackingEstimatedFailed;

  /// No description provided for @prayerTrackingEstimatedBadge.
  ///
  /// In en, this message translates to:
  /// **'Approximate location'**
  String get prayerTrackingEstimatedBadge;

  /// No description provided for @prayerCalcMethodLabel.
  ///
  /// In en, this message translates to:
  /// **'Calculation Method'**
  String get prayerCalcMethodLabel;

  /// No description provided for @prayerCalcMethodHint.
  ///
  /// In en, this message translates to:
  /// **'Select the method used to calculate prayer times for your region'**
  String get prayerCalcMethodHint;

  /// No description provided for @prayerMadhabLabel.
  ///
  /// In en, this message translates to:
  /// **'Asr Calculation (Madhab)'**
  String get prayerMadhabLabel;

  /// No description provided for @prayerMadhabHint.
  ///
  /// In en, this message translates to:
  /// **'Shafi\'i/Maliki/Hanbali: earlier Asr. Hanafi: later Asr.'**
  String get prayerMadhabHint;

  /// No description provided for @prayerHighLatRuleLabel.
  ///
  /// In en, this message translates to:
  /// **'High Latitude Rule'**
  String get prayerHighLatRuleLabel;

  /// No description provided for @prayerHighLatRuleHint.
  ///
  /// In en, this message translates to:
  /// **'Applies to regions above ~48°N (Europe, Canada, Russia, etc.)'**
  String get prayerHighLatRuleHint;

  /// No description provided for @prayerWidgetRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update prayer times. Check location in settings.'**
  String get prayerWidgetRefreshFailed;

  /// No description provided for @prayerWidgetRefreshLocationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Location unavailable. Using stored location or set location in settings.'**
  String get prayerWidgetRefreshLocationUnavailable;

  /// No description provided for @overlayDisplayDurationTitle.
  ///
  /// In en, this message translates to:
  /// **'Close the reminder automatically'**
  String get overlayDisplayDurationTitle;

  /// No description provided for @overlayDisplayDurationManual.
  ///
  /// In en, this message translates to:
  /// **'Keep it until I close it'**
  String get overlayDisplayDurationManual;

  /// No description provided for @overlayDisplayDurationSeconds.
  ///
  /// In en, this message translates to:
  /// **'After {seconds} seconds'**
  String overlayDisplayDurationSeconds(int seconds);

  /// No description provided for @overlayEnabledLabel.
  ///
  /// In en, this message translates to:
  /// **'Enable reminder overlay'**
  String get overlayEnabledLabel;

  /// No description provided for @overlayEnabledHint.
  ///
  /// In en, this message translates to:
  /// **'Turn off to stop the reminder screen from appearing over blocked apps. Prayer times and notifications keep working.'**
  String get overlayEnabledHint;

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

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @minutesShort.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String minutesShort(int minutes);

  /// No description provided for @requiredPermissions.
  ///
  /// In en, this message translates to:
  /// **'Required Permissions'**
  String get requiredPermissions;

  /// No description provided for @usageAccessLabel.
  ///
  /// In en, this message translates to:
  /// **'Usage Access'**
  String get usageAccessLabel;

  /// No description provided for @usageAccessHint.
  ///
  /// In en, this message translates to:
  /// **'To detect which apps are opened'**
  String get usageAccessHint;

  /// No description provided for @overlayPermissionLabel.
  ///
  /// In en, this message translates to:
  /// **'Display Over Apps'**
  String get overlayPermissionLabel;

  /// No description provided for @overlayPermissionHint.
  ///
  /// In en, this message translates to:
  /// **'To show reminder overlay'**
  String get overlayPermissionHint;

  /// No description provided for @notificationPermissionLabel.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationPermissionLabel;

  /// No description provided for @notificationPermissionHint.
  ///
  /// In en, this message translates to:
  /// **'For prayer time notifications'**
  String get notificationPermissionHint;

  /// No description provided for @locationPermissionLabel.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get locationPermissionLabel;

  /// No description provided for @locationPermissionHint.
  ///
  /// In en, this message translates to:
  /// **'For accurate prayer times'**
  String get locationPermissionHint;

  /// No description provided for @permissionGranted.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get permissionGranted;

  /// No description provided for @permissionFix.
  ///
  /// In en, this message translates to:
  /// **'FIX'**
  String get permissionFix;

  /// No description provided for @languageSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'LANGUAGE'**
  String get languageSectionTitle;

  /// No description provided for @themeSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'THEME'**
  String get themeSectionTitle;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get themeAuto;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'Soon'**
  String get comingSoon;

  /// No description provided for @supportSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'SUPPORT'**
  String get supportSectionTitle;

  /// No description provided for @donationDescription.
  ///
  /// In en, this message translates to:
  /// **'Support the developer to keep the app free and ad-free.'**
  String get donationDescription;

  /// No description provided for @donateButtonLabel.
  ///
  /// In en, this message translates to:
  /// **'Buy me a coffee'**
  String get donateButtonLabel;

  /// No description provided for @otherSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'OTHER'**
  String get otherSectionTitle;

  /// No description provided for @resetAllDataLabel.
  ///
  /// In en, this message translates to:
  /// **'Reset All Data'**
  String get resetAllDataLabel;

  /// No description provided for @clearAllDataButton.
  ///
  /// In en, this message translates to:
  /// **'Clear All Data'**
  String get clearAllDataButton;

  /// No description provided for @allDataClearedSuccess.
  ///
  /// In en, this message translates to:
  /// **'All data cleared successfully'**
  String get allDataClearedSuccess;

  /// No description provided for @errorClearingData.
  ///
  /// In en, this message translates to:
  /// **'Error clearing data: {error}'**
  String errorClearingData(String error);

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @helpAndFaq.
  ///
  /// In en, this message translates to:
  /// **'Help & FAQ'**
  String get helpAndFaq;

  /// No description provided for @helpAndFaqSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Get help and answers to common questions'**
  String get helpAndFaqSubtitle;

  /// No description provided for @aboutHesn.
  ///
  /// In en, this message translates to:
  /// **'About Hesn'**
  String get aboutHesn;

  /// No description provided for @exportData.
  ///
  /// In en, this message translates to:
  /// **'Export Data'**
  String get exportData;

  /// No description provided for @exportDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Download your app data as JSON'**
  String get exportDataSubtitle;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @warning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get warning;

  /// No description provided for @resetDataConfirmationTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset All Data?'**
  String get resetDataConfirmationTitle;

  /// No description provided for @resetDataConfirmationContent.
  ///
  /// In en, this message translates to:
  /// **'This will delete all your statistics, settings, and blocked apps. This action cannot be undone.'**
  String get resetDataConfirmationContent;

  /// No description provided for @clearDataConfirmationTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear All Data?'**
  String get clearDataConfirmationTitle;

  /// No description provided for @clearDataConfirmationContent.
  ///
  /// In en, this message translates to:
  /// **'This will delete all your app data including:\n• Settings\n• Statistics\n• Bookmarks\n• Blocked apps\n• Prayer records\n\nThis action cannot be undone.'**
  String get clearDataConfirmationContent;

  /// No description provided for @homeTagline.
  ///
  /// In en, this message translates to:
  /// **'Building your spiritual fortress, one choice at a time'**
  String get homeTagline;

  /// No description provided for @aboutHesnContent.
  ///
  /// In en, this message translates to:
  /// **'Hesn (حصن) - Your Spiritual Fortress\n\nVersion 1.0.0\n\nAn Islamic productivity app designed to help you build better digital habits through Quran and Supplications.\n\nBuilt with ❤️ and تقوى'**
  String get aboutHesnContent;

  /// No description provided for @privacyPolicyContent.
  ///
  /// In en, this message translates to:
  /// **'Your privacy is important to us. All data is stored locally on your device. We do not collect or transmit any personal information.\n\nThe app requires permissions to:\n• Monitor app usage (to detect blocked apps)\n• Display overlays (to show content)\n• Access location (for accurate prayer times)\n• Send notifications (for prayer reminders)\n\nAll data remains on your device and is never shared.'**
  String get privacyPolicyContent;

  /// No description provided for @exportedDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Exported Data'**
  String get exportedDataTitle;

  /// No description provided for @exportedDataContent.
  ///
  /// In en, this message translates to:
  /// **'Your data has been exported:\n\n{json}...'**
  String exportedDataContent(String json);

  /// No description provided for @errorExportingData.
  ///
  /// In en, this message translates to:
  /// **'Error exporting data: {error}'**
  String errorExportingData(String error);

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @privacyAndData.
  ///
  /// In en, this message translates to:
  /// **'Privacy & Data'**
  String get privacyAndData;

  /// No description provided for @privacyPolicySubtitle.
  ///
  /// In en, this message translates to:
  /// **'View our privacy policy'**
  String get privacyPolicySubtitle;

  /// No description provided for @clearDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Delete all app data and reset to defaults'**
  String get clearDataSubtitle;

  /// No description provided for @restoreHiddenSections.
  ///
  /// In en, this message translates to:
  /// **'Restore Hidden Sections'**
  String get restoreHiddenSections;

  /// No description provided for @helpTopic1Title.
  ///
  /// In en, this message translates to:
  /// **'How do overlays work?'**
  String get helpTopic1Title;

  /// No description provided for @helpTopic1Content.
  ///
  /// In en, this message translates to:
  /// **'Overlays appear when you open a blocked app. They show a verse or dhikr that you can read. Swipe down to dismiss and continue using the app, or tap \"Keep Reading\" to open Hesn at that content.'**
  String get helpTopic1Content;

  /// No description provided for @helpTopic2Title.
  ///
  /// In en, this message translates to:
  /// **'How to block apps?'**
  String get helpTopic2Title;

  /// No description provided for @helpTopic2Content.
  ///
  /// In en, this message translates to:
  /// **'Go to Settings > Blocked Apps and select the apps you want to block. When you open these apps, an overlay will appear with content.'**
  String get helpTopic2Content;

  /// No description provided for @helpTopic3Title.
  ///
  /// In en, this message translates to:
  /// **'Why isn\'t the overlay appearing?'**
  String get helpTopic3Title;

  /// No description provided for @helpTopic3Content.
  ///
  /// In en, this message translates to:
  /// **'Make sure you have:\n1. Granted Usage Access permission\n2. Granted Overlay permission\n3. Selected at least one blocked app\n4. The monitoring service is running\n\nCheck Settings > Permissions to verify all permissions are granted.'**
  String get helpTopic3Content;

  /// No description provided for @helpTopic4Title.
  ///
  /// In en, this message translates to:
  /// **'How does content scheduling work?'**
  String get helpTopic4Title;

  /// No description provided for @helpTopic4Content.
  ///
  /// In en, this message translates to:
  /// **'The app automatically schedules content for overlays. It alternates between Quran verses and adhkar (remembrances), following your reading progress. Content advances each time you see an overlay.'**
  String get helpTopic4Content;

  /// No description provided for @helpTopic5Title.
  ///
  /// In en, this message translates to:
  /// **'How to use prayer times?'**
  String get helpTopic5Title;

  /// No description provided for @helpTopic5Content.
  ///
  /// In en, this message translates to:
  /// **'Prayer times are calculated based on your location. Make sure Location permission is granted. You can mark prayers as completed in the overlay or in the app. Prayer notifications will remind you at prayer times.'**
  String get helpTopic5Content;

  /// No description provided for @helpTopic6Title.
  ///
  /// In en, this message translates to:
  /// **'What are content notifications?'**
  String get helpTopic6Title;

  /// No description provided for @helpTopic6Content.
  ///
  /// In en, this message translates to:
  /// **'Content notifications show verses or adhkar when you haven\'t opened a blocked app for a certain time. This helps you stay connected even when not using blocked apps. You can configure the interval in Settings.'**
  String get helpTopic6Content;

  /// No description provided for @helpTopic7Title.
  ///
  /// In en, this message translates to:
  /// **'How to reset counters?'**
  String get helpTopic7Title;

  /// No description provided for @helpTopic7Content.
  ///
  /// In en, this message translates to:
  /// **'Adhkar counters can be reset from the Adhkar screen. Tap the reset button to start counting from zero again.'**
  String get helpTopic7Content;

  /// No description provided for @helpTopic8Title.
  ///
  /// In en, this message translates to:
  /// **'How to bookmark verses?'**
  String get helpTopic8Title;

  /// No description provided for @helpTopic8Content.
  ///
  /// In en, this message translates to:
  /// **'While reading Quran, tap the bookmark icon to save a verse. Access your bookmarks from the Bookmarks screen in the main menu.'**
  String get helpTopic8Content;

  /// No description provided for @contentTypeSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'CONTENT TYPE'**
  String get contentTypeSectionTitle;

  /// No description provided for @contentTypeQuran.
  ///
  /// In en, this message translates to:
  /// **'Quran only'**
  String get contentTypeQuran;

  /// No description provided for @contentTypeAdhkar.
  ///
  /// In en, this message translates to:
  /// **'Adhkar only'**
  String get contentTypeAdhkar;

  /// No description provided for @contentTypeBoth.
  ///
  /// In en, this message translates to:
  /// **'Both (Quran & Adhkar)'**
  String get contentTypeBoth;

  /// No description provided for @contentTypeHint.
  ///
  /// In en, this message translates to:
  /// **'Choose what content to show in overlays and notifications'**
  String get contentTypeHint;

  /// No description provided for @startupErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Unable to Start App'**
  String get startupErrorTitle;

  /// No description provided for @startupRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get startupRetry;

  /// No description provided for @startupRetrying.
  ///
  /// In en, this message translates to:
  /// **'Retrying...'**
  String get startupRetrying;

  /// No description provided for @startupClearDataRetry.
  ///
  /// In en, this message translates to:
  /// **'Clear Data & Retry'**
  String get startupClearDataRetry;

  /// No description provided for @startupClearDataRetryTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear Data & Retry?'**
  String get startupClearDataRetryTitle;

  /// No description provided for @startupClearDataRetryContent.
  ///
  /// In en, this message translates to:
  /// **'This will delete all app data (settings, statistics, bookmarks, blocked apps) and try again. You will need to complete setup again. Use this only if Retry keeps failing.'**
  String get startupClearDataRetryContent;

  /// No description provided for @startupErrorDatabase.
  ///
  /// In en, this message translates to:
  /// **'Unable to load app data. Please try again. If the problem persists, try restarting your device.'**
  String get startupErrorDatabase;

  /// No description provided for @startupErrorStorage.
  ///
  /// In en, this message translates to:
  /// **'Unable to access app storage. Please check your device storage and try again.'**
  String get startupErrorStorage;

  /// No description provided for @startupErrorPermission.
  ///
  /// In en, this message translates to:
  /// **'App needs permission to function properly. Please grant required permissions in settings.'**
  String get startupErrorPermission;

  /// No description provided for @startupErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Connection issue detected. Please check your internet connection and try again.'**
  String get startupErrorNetwork;

  /// No description provided for @startupErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'An error occurred while starting the app. Please try again. If the problem continues, try restarting the app or your device.'**
  String get startupErrorGeneric;

  /// No description provided for @markedAsLastRead.
  ///
  /// In en, this message translates to:
  /// **'Marked as last read'**
  String get markedAsLastRead;

  /// No description provided for @bookmarkRemoved.
  ///
  /// In en, this message translates to:
  /// **'Bookmark removed'**
  String get bookmarkRemoved;

  /// No description provided for @copiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get copiedToClipboard;

  /// No description provided for @settingsTestNotificationIn3s.
  ///
  /// In en, this message translates to:
  /// **'Test notification (in 3s)'**
  String get settingsTestNotificationIn3s;

  /// No description provided for @settingsContentNotificationIn3s.
  ///
  /// In en, this message translates to:
  /// **'Content notification in 3 seconds'**
  String get settingsContentNotificationIn3s;

  /// No description provided for @settingsFailedWithError.
  ///
  /// In en, this message translates to:
  /// **'Failed: {error}'**
  String settingsFailedWithError(String error);

  /// No description provided for @settingsBatteryGuide.
  ///
  /// In en, this message translates to:
  /// **'Battery & Auto-start Guide'**
  String get settingsBatteryGuide;

  /// No description provided for @settingsBatteryGuideTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep Hisn alive in background'**
  String get settingsBatteryGuideTitle;

  /// No description provided for @settingsBatteryGuideBody.
  ///
  /// In en, this message translates to:
  /// **'1. Disable battery optimization for Hisn.\n2. Enable auto-start on your OEM settings.\n3. Keep notifications allowed.\n4. Open the app once after reboot/update.'**
  String get settingsBatteryGuideBody;

  /// No description provided for @settingsBatterySettings.
  ///
  /// In en, this message translates to:
  /// **'Battery Settings'**
  String get settingsBatterySettings;

  /// No description provided for @settingsAutoStart.
  ///
  /// In en, this message translates to:
  /// **'Auto-start'**
  String get settingsAutoStart;

  /// No description provided for @settingsWhitelistHisn.
  ///
  /// In en, this message translates to:
  /// **'Whitelist Hisn'**
  String get settingsWhitelistHisn;

  /// No description provided for @reviewPromptTitle.
  ///
  /// In en, this message translates to:
  /// **'Enjoying Hisn?'**
  String get reviewPromptTitle;

  /// No description provided for @reviewPromptMessage.
  ///
  /// In en, this message translates to:
  /// **'If Hisn helps you remember Allah, a quick rating would mean a lot to us.'**
  String get reviewPromptMessage;

  /// No description provided for @reviewPromptRate.
  ///
  /// In en, this message translates to:
  /// **'Rate on Store'**
  String get reviewPromptRate;

  /// No description provided for @reviewPromptLater.
  ///
  /// In en, this message translates to:
  /// **'Maybe Later'**
  String get reviewPromptLater;

  /// No description provided for @appSelectionSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get appSelectionSelectAll;

  /// No description provided for @appSelectionDeselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect all'**
  String get appSelectionDeselectAll;

  /// No description provided for @quranTabSurahs.
  ///
  /// In en, this message translates to:
  /// **'Surahs'**
  String get quranTabSurahs;

  /// No description provided for @quranTabPages.
  ///
  /// In en, this message translates to:
  /// **'Pages'**
  String get quranTabPages;

  /// No description provided for @quranTabJuz.
  ///
  /// In en, this message translates to:
  /// **'Juz'**
  String get quranTabJuz;

  /// No description provided for @quranPageLabel.
  ///
  /// In en, this message translates to:
  /// **'Page {number}'**
  String quranPageLabel(int number);

  /// No description provided for @quranJuzLabel.
  ///
  /// In en, this message translates to:
  /// **'Juz {number}'**
  String quranJuzLabel(int number);

  /// No description provided for @quranHizbLabel.
  ///
  /// In en, this message translates to:
  /// **'Hizb {number}'**
  String quranHizbLabel(int number);

  /// No description provided for @quranRubLabel.
  ///
  /// In en, this message translates to:
  /// **'{quarter}'**
  String quranRubLabel(String quarter);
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
