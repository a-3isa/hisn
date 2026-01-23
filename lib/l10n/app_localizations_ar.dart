// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get onboardingSkip => 'تخطي';

  @override
  String get onboardingBack => 'رجوع';

  @override
  String get onboardingNext => 'التالي';

  @override
  String get onboardingGetStarted => 'ابدأ الآن';

  @override
  String get onboarding1Headline => 'حوّل كل لحظة إلى نمو روحي';

  @override
  String get onboarding1Body =>
      'كل مرة تفتح فيها تطبيقاً مُلهياً، شاهد آيات قرآنية جميلة وأحاديث وحكم بدلاً منه.';

  @override
  String get onboarding1Arabic => 'حوّل كل لحظة إلى نمو روحي';

  @override
  String get onboarding2Headline => 'أنت تختار طريقك';

  @override
  String get onboarding2Body =>
      'أغلق التطبيق وكن منتجاً، أو استمر. بدون حكم، فقط وعي.';

  @override
  String get onboarding2Arabic => 'أنت تختار طريقك';

  @override
  String get onboarding3Headline => 'شاهد نموك';

  @override
  String get onboarding3Body => 'تابع تقدمك، وابنِ عادات أفضل، وقوِّ انضباطك.';

  @override
  String get onboarding3Arabic => 'شاهد نموك';

  @override
  String get onboarding4Headline => 'فعّل الحماية';

  @override
  String get onboarding4Body =>
      'امنح الأذونات للسماح لحصن بحمايتك عند فتح التطبيقات المُلهية.';

  @override
  String get onboarding4Arabic => 'فعّل الحماية';

  @override
  String get permissionOverlay => '١. السماح بالعرض فوق التطبيقات';

  @override
  String get permissionOverlaySubtitle => 'عرض شاشة القفل فوق التطبيقات';

  @override
  String get permissionUsage => '٢. صلاحية الاستخدام';

  @override
  String get permissionUsageSubtitle => 'اكتشاف فتح التطبيقات';

  @override
  String get permissionNotification => '٣. الإشعارات';

  @override
  String get permissionNotificationSubtitle => 'الحفاظ على الحماية نشطة';

  @override
  String get permissionLocation => '٤. الموقع';

  @override
  String get permissionLocationSubtitle => 'لحساب أوقات الصلاة بدقة';

  @override
  String get adhkar => 'الأذكار';

  @override
  String get dailyTasks => 'المهام اليومية';

  @override
  String get morningAdhkar => 'أذكار الصباح';

  @override
  String get eveningAdhkar => 'أذكار المساء';

  @override
  String get afterPrayer => 'أذكار بعد الصلاة';

  @override
  String get beforeSleep => 'أذكار النوم';

  @override
  String get counter => 'العداد';

  @override
  String get tasksCompleted => 'المهام المكتملة';

  @override
  String get resetCounters => 'إعادة تعيين العداد';

  @override
  String get quickActions => 'أفعال سريعة';

  @override
  String get settingsFrequencyTitle => 'تكرار المقاطعة';

  @override
  String get frequencyAlways => 'دائماً (كل مرة)';

  @override
  String get frequencyEvery10Min => 'كل 10 دقائق';

  @override
  String get frequencyEvery20Min => 'كل 20 دقيقة';

  @override
  String get frequencyEvery30Min => 'كل 30 دقيقة';

  @override
  String get frequencyEvery60Min => 'كل 60 دقيقة';

  @override
  String get frequencyStatusActive => 'يعمل عند كل فتح للتطبيق';

  @override
  String get frequencyStatusNextTrigger =>
      'سيتم تفعيل المحتوى عند الفتح القادم';

  @override
  String get frequencyStatusReady => 'جاهز للمقاطعة التالية';

  @override
  String frequencyStatusCountdown(int minutes) {
    return 'المقاطعة التالية خلال ~$minutes دقيقة';
  }
}
