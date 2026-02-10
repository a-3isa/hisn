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
  String get onboarding1Headline => 'حصنك الروحي';

  @override
  String get onboarding1Body =>
      'حصن يحوّل وقت الشاشة إلى ذكر. عندما تفتح تطبيقاتٍ حدّدتها كمُلهية، تظهر آية أو ذكر—اقرأها ثم تابع أو افتح التطبيق.';

  @override
  String get onboarding1Arabic => 'حصنك الروحي';

  @override
  String get onboarding2Headline => 'كيف يعمل';

  @override
  String get onboarding2Body =>
      'اختر التطبيقات التي تُظهر التذكير (مثلاً التواصل أو الألعاب). عند فتح أحدها تظهر آية أو ذكر فوق التطبيق. اسحب للإغلاق أو اضغط «واصل القراءة» لفتح حصن عند تلك الآية.';

  @override
  String get onboarding2Arabic => 'كيف يعمل';

  @override
  String get onboarding3Headline => 'القرآن والتلاوة';

  @override
  String get onboarding3Body =>
      'القرآن كاملاً مع التلاوة الصوتية، وآخر آية مقروءة وتتبع التقدّم.';

  @override
  String get onboarding3Arabic => 'القرآن والتلاوة';

  @override
  String get onboarding4Headline => 'الأذكار والأذان والصلاة';

  @override
  String get onboarding4Body =>
      'أذكار حصن المسلم، والأذان وأوقات الصلاة، والمحفوظات.';

  @override
  String get onboarding4Arabic => 'الأذكار والأذان والصلاة';

  @override
  String get onboarding5Headline => 'فعّل التذكير';

  @override
  String get onboarding5Body =>
      'اسمح بالعرض فوق التطبيقات وصلاحية الاستخدام ليُظهر حصن آية أو ذكر عند فتح تلك التطبيقات. اختياري: الإشعارات والموقع لأوقات الصلاة.';

  @override
  String get onboarding5Arabic => 'فعّل التذكير';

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
  String get permissionAccessibility => '٥. خدمة إمكانية الوصول';

  @override
  String get permissionAccessibilitySubtitle => 'مطلوب للإخفاء الذكي';

  @override
  String get adhkar => 'الأذكار';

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

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageEnglish => 'الإنجليزية';

  @override
  String get contentNotificationTitle => 'إشعار المحتوى';

  @override
  String get contentNotificationOff => 'إيقاف';

  @override
  String get contentNotification30Min => 'كل 30 دقيقة';

  @override
  String get contentNotification60Min => 'كل ساعة';

  @override
  String get contentNotification120Min => 'كل ساعتين';

  @override
  String get contentNotificationHint =>
      'عرض آية أو ذكر في إشعار عندما لا تفتح تطبيقاً محظوراً لهذه المدة. إشعار واحد فقط—اقرأه أو احذفه للسماح بالتالي.';

  @override
  String get adhanSectionTitle => 'الأذان';

  @override
  String get adhanMuteLabel => 'كتم صوت الأذان';

  @override
  String get adhanMuteHint => 'إظهار إشعار وقت الصلاة دون تشغيل صوت الأذان';

  @override
  String get adhanVibrateLabel => 'اهتزاز عند الأذان';

  @override
  String get adhanVibrateHint => 'اهتزاز الجهاز عند ظهور إشعار الأذان';

  @override
  String get showOverlayDuringUsageLabel =>
      'إظهار الشاشة أثناء استخدام التطبيق';

  @override
  String get showOverlayDuringUsageHint =>
      'إظهار الشاشة مرة أخرى أثناء بقائك في التطبيق المحظور، بنفس المدة أعلاه (مثلاً كل 10 دقائق)';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String minutesShort(int minutes) {
    return '$minutes دقيقة';
  }

  @override
  String get requiredPermissions => 'الصلاحيات المطلوبة';

  @override
  String get usageAccessLabel => 'إذن الوصول للاستخدام';

  @override
  String get usageAccessHint => 'للكشف عن التطبيقات المفتوحة';

  @override
  String get overlayPermissionLabel => 'العرض فوق التطبيقات';

  @override
  String get overlayPermissionHint => 'لإظهار شاشة التذكير';

  @override
  String get notificationPermissionLabel => 'الإشعارات';

  @override
  String get notificationPermissionHint => 'لإشعارات أوقات الصلاة';

  @override
  String get locationPermissionLabel => 'الموقع';

  @override
  String get locationPermissionHint => 'لتحديد أوقات الصلاة بدقة';

  @override
  String get permissionGranted => 'ممنوح';

  @override
  String get permissionFix => 'إصلاح';

  @override
  String get languageSectionTitle => 'اللغة';

  @override
  String get themeSectionTitle => 'المظهر';

  @override
  String get themeDark => 'داكن';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeAuto => 'تلقائي';

  @override
  String get comingSoon => 'قريباً';

  @override
  String get supportSectionTitle => 'الدعم';

  @override
  String get donationDescription =>
      'التبرع اختياري لدعم الفريق لمواصلة تطوير التطبيق وجعلك سعيداً';

  @override
  String get donateButtonLabel => 'تبرع الآن';

  @override
  String get otherSectionTitle => 'أخرى';

  @override
  String get resetAllDataLabel => 'إعادة ضبط جميع البيانات';

  @override
  String get clearAllDataButton => 'مسح جميع البيانات';

  @override
  String get allDataClearedSuccess => 'تم مسح جميع البيانات بنجاح';

  @override
  String errorClearingData(String error) {
    return 'خطأ في مسح البيانات: $error';
  }

  @override
  String get privacyPolicy => 'سياسة الخصوصية';

  @override
  String get helpAndFaq => 'المساعدة والأسئلة الشائعة';

  @override
  String get helpAndFaqSubtitle => 'احصل على المساعدة وإجابات للأسئلة الشائعة';

  @override
  String get aboutHesn => 'عن حصن';

  @override
  String get exportData => 'تصدير البيانات';

  @override
  String get exportDataSubtitle => 'تحميل بيانات التطبيق كملف JSON';

  @override
  String get cancel => 'إلغاء';

  @override
  String get reset => 'إعادة تعيين';

  @override
  String get delete => 'حذف';

  @override
  String get warning => 'تنبيه';

  @override
  String get resetDataConfirmationTitle => 'إعادة ضبط جميع البيانات؟';

  @override
  String get resetDataConfirmationContent =>
      'سيتم حذف جميع الإحصائيات والإعدادات والتطبيقات المحظورة. لا يمكن التراجع عن هذا الإجراء.';

  @override
  String get clearDataConfirmationTitle => 'مسح جميع البيانات؟';

  @override
  String get clearDataConfirmationContent =>
      'سيتم حذف جميع بيانات التطبيق بما في ذلك:\n• الإعدادات\n• الإحصائيات\n• المحفوظات\n• التطبيقات المحظورة\n• سجلات الصلاة\n\nلا يمكن التراجع عن هذا الإجراء.';

  @override
  String get homeTagline => 'بناء حصنك الروحي، خياراً تلو الآخر';

  @override
  String get aboutHesnContent =>
      'حصن - حصنك الروحي\n\nالإصدار 1.0.0\n\nتطبيق إسلامي للإنتاجية مصمم لمساعدتك في بناء عادات رقمية أفضل من خلال القرآن والأذكار.\n\nصنع بـ ❤️ و تقوى';

  @override
  String get privacyPolicyContent =>
      'خصوصيتك مهمة لنا. يتم تخزين جميع البيانات محلياً على جهازك. لا نقوم بجمع أو نقل أي معلومات شخصية.\n\nيتطلب التطبيق أذونات لـ:\n• مراقبة استخدام التطبيق (للكشف عن التطبيقات المحظورة)\n• العرض فوق التطبيقات (لإظهار المحتوى)\n• الوصول للموقع (لأوقات الصلاة الدقيقة)\n• إرسال الإشعارات (للتذكير بالصلاة)\n\nجميع البيانات تبقى على جهازك ولا تتم مشاركتها أبداً.';

  @override
  String get exportedDataTitle => 'البيانات المصدرة';

  @override
  String exportedDataContent(String json) {
    return 'تم تصدير بياناتك:\n\n$json...';
  }

  @override
  String errorExportingData(String error) {
    return 'خطأ في تصدير البيانات: $error';
  }

  @override
  String get ok => 'حسناً';

  @override
  String get privacyAndData => 'الخصوصية والبيانات';

  @override
  String get privacyPolicySubtitle => 'عرض سياسة الخصوصية';

  @override
  String get clearDataSubtitle => 'حذف جميع البيانات وإعادة تعيين الإعدادات';

  @override
  String get restoreHiddenSections => 'استعادة الأقسام المخفية';
}
