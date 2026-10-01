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
  String get prayerTrackingLabel => 'تتبع أوقات الصلاة';

  @override
  String get prayerTrackingHint => 'احسب أوقات الصلاة بناءً على موقعك';

  @override
  String get prayerTrackingLocationNotSet =>
      '⚠ الموقع غير مُعيَّن — اضغط للإعداد';

  @override
  String get prayerTrackingLocationRequiredTitle => '📍 الموقع مطلوب';

  @override
  String get prayerTrackingLocationRequiredBody =>
      'لحساب أوقات الصلاة بدقة، يحتاج تطبيق حصن إلى موقعك الجغرافي. سيبقى تتبع الصلاة متوقفًا حتى يتم تحديد الموقع.';

  @override
  String get prayerTrackingEnableLocation => 'تفعيل الموقع';

  @override
  String get prayerTrackingNotNow => 'ليس الآن';

  @override
  String get prayerTrackingPermissionDenied =>
      'تم رفض إذن الموقع. يبقى تتبع الصلاة متوقفًا.';

  @override
  String get prayerTrackingLocationFetchFailed =>
      'تعذر تحديد موقعك. يبقى تتبع الصلاة متوقفًا.';

  @override
  String get prayerTrackingLocationHint =>
      'يُفضَّل استخدام GPS الدقيق. في حال عدم توفره، سيُستخدم موقع تقريبي عبر الإنترنت.';

  @override
  String get prayerTrackingEstimatedEnabled =>
      'تم تفعيل تتبع الصلاة باستخدام موقع تقريبي.';

  @override
  String get prayerTrackingEstimatedFailed =>
      'تعذر الحصول على أي موقع. يبقى تتبع الصلاة متوقفًا.';

  @override
  String get prayerTrackingEstimatedBadge => 'موقع تقريبي';

  @override
  String get prayerCalcMethodLabel => 'طريقة الحساب';

  @override
  String get prayerCalcMethodHint =>
      'اختر الطريقة المستخدمة لحساب أوقات الصلاة في منطقتك';

  @override
  String get prayerMadhabLabel => 'حساب العصر (المذهب)';

  @override
  String get prayerMadhabHint =>
      'الشافعي/المالكي/الحنبلي: عصر مبكر. الحنفي: عصر متأخر.';

  @override
  String get prayerHighLatRuleLabel => 'قاعدة خطوط العرض العالية';

  @override
  String get prayerHighLatRuleHint =>
      'تُطبَّق للمناطق فوق ~48 درجة شمالاً (أوروبا، كندا، روسيا، إلخ)';

  @override
  String get prayerWidgetRefreshFailed =>
      'تعذّر تحديث أوقات الصلاة. تحقق من الموقع في الإعدادات.';

  @override
  String get prayerWidgetRefreshLocationUnavailable =>
      'الموقع غير متوفر. جارٍ استخدام الموقع المحفوظ أو حدّث الموقع في الإعدادات.';

  @override
  String get overlayDisplayDurationTitle => 'إغلاق التذكير تلقائيًا';

  @override
  String get overlayDisplayDurationManual => 'يبقى حتى أغلقه بنفسي';

  @override
  String overlayDisplayDurationSeconds(int seconds) {
    return 'بعد $seconds ثانية';
  }

  @override
  String get overlayEnabledLabel => 'تفعيل شاشة التذكير';

  @override
  String get overlayEnabledHint =>
      'أوقفه لمنع ظهور شاشة التذكير فوق التطبيقات المحظورة. مواقيت الصلاة والإشعارات تستمر في العمل.';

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
      'دعمك يساعدنا على ابقاء التطبيق مجاني وخالي من الاعلانات';

  @override
  String get donateButtonLabel => 'اشتر لي قهوة';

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
  String get exportDataSubtitle => 'تنزيل بيانات التطبيق كملف JSON';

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

  @override
  String get helpTopic1Title => 'كيف تعمل شاشات التذكير؟';

  @override
  String get helpTopic1Content =>
      'تظهر شاشات التذكير عند فتح تطبيق محظور. تعرض آية أو ذكراً يمكنك قراءته. اسحب للأسفل للإغلاق ومتابعة استخدام التطبيق، أو اضغط على «واصل القراءة» لفتح تطبيق حصن عند ذلك المحتوى.';

  @override
  String get helpTopic2Title => 'كيف يتم حظر التطبيقات؟';

  @override
  String get helpTopic2Content =>
      'اذهب إلى الإعدادات > التطبيقات المحظورة واختر التطبيقات التي تريد حظرها. عند فتح هذه التطبيقات، ستظهر شاشة تذكير بالمحتوى.';

  @override
  String get helpTopic3Title => 'لماذا لا تظهر شاشة التذكير؟';

  @override
  String get helpTopic3Content =>
      'تأكد من:\n١. منح إذن الوصول للاستخدام\n٢. منح إذن العرض فوق التطبيقات\n٣. اختيار تطبيق محظور واحد على الأقل\n٤. خدمة المراقبة قيد التشغيل\n\nتحقق من الإعدادات > الصلاحيات للتأكد من منح جميع الأذونات.';

  @override
  String get helpTopic4Title => 'كيف تعمل جدولة المحتوى؟';

  @override
  String get helpTopic4Content =>
      'يقوم التطبيق بجدولة المحتوى تلقائياً. يتناوب بين آيات القرآن والأذكار، متتبعاً تقدمك في القراءة. يتقدم المحتوى في كل مرة ترى فيها شاشة تذكير.';

  @override
  String get helpTopic5Title => 'كيفية استخدام أوقات الصلاة؟';

  @override
  String get helpTopic5Content =>
      'يتم حساب أوقات الصلاة بناءً على موقعك. تأكد من منح إذن الموقع. يمكنك تحديد الصلوات كمكتملة في شاشة التذكير أو في التطبيق. ستذكرك إشعارات الصلاة في أوقات الصلاة.';

  @override
  String get helpTopic6Title => 'ما هي إشعارات المحتوى؟';

  @override
  String get helpTopic6Content =>
      'تعرض إشعارات المحتوى آيات أو أذكاراً عندما لا تفتح تطبيقاً محظوراً لفترة معينة. يساعدك هذا على البقاء متصلاً حتى عند عدم استخدام التطبيقات المحظورة. يمكنك ضبط الفترة في الإعدادات.';

  @override
  String get helpTopic7Title => 'كيفية إعادة تعيين العدادات؟';

  @override
  String get helpTopic7Content =>
      'يمكن إعادة تعيين عدادات الأذكار من شاشة الأذكار. اضغط على زر إعادة التعيين للبدء من الصفر مرة أخرى.';

  @override
  String get helpTopic8Title => 'كيفية حفظ الآيات؟';

  @override
  String get helpTopic8Content =>
      'أثناء قراءة القرآن، اضغط على أيقونة الإشارة المرجعية لحفظ الآية. يمكنك الوصول إلى محفوظاتك من شاشة المحفوظات في القائمة الرئيسية.';

  @override
  String get contentTypeSectionTitle => 'نوع المحتوى';

  @override
  String get contentTypeQuran => 'القرآن فقط';

  @override
  String get contentTypeAdhkar => 'الأذكار فقط';

  @override
  String get contentTypeBoth => 'الاثنان (القرآن والأذكار)';

  @override
  String get contentTypeHint => 'اختر نوع المحتوى المعروض في الشاشة والإشعارات';

  @override
  String get startupErrorTitle => 'تعذر تشغيل التطبيق';

  @override
  String get startupRetry => 'إعادة المحاولة';

  @override
  String get startupRetrying => 'جاري إعادة المحاولة...';

  @override
  String get startupClearDataRetry => 'مسح البيانات وإعادة المحاولة';

  @override
  String get startupClearDataRetryTitle => 'مسح البيانات وإعادة المحاولة؟';

  @override
  String get startupClearDataRetryContent =>
      'سيؤدي هذا إلى حذف جميع بيانات التطبيق (الإعدادات والإحصائيات والمحفوظات والتطبيقات المحظورة) ثم إعادة المحاولة. ستحتاج إلى إكمال الإعداد مرة أخرى. استخدم هذا الخيار فقط إذا استمرت إعادة المحاولة بالفشل.';

  @override
  String get startupErrorDatabase =>
      'تعذر تحميل بيانات التطبيق. حاول مرة أخرى. إذا استمرت المشكلة، أعد تشغيل جهازك.';

  @override
  String get startupErrorStorage =>
      'تعذر الوصول إلى تخزين التطبيق. تحقق من مساحة الجهاز ثم حاول مرة أخرى.';

  @override
  String get startupErrorPermission =>
      'يحتاج التطبيق إلى صلاحيات للعمل بشكل صحيح. يرجى منح الصلاحيات المطلوبة من الإعدادات.';

  @override
  String get startupErrorNetwork =>
      'تم اكتشاف مشكلة في الاتصال. تحقق من اتصال الإنترنت ثم حاول مرة أخرى.';

  @override
  String get startupErrorGeneric =>
      'حدث خطأ أثناء تشغيل التطبيق. حاول مرة أخرى. إذا استمرت المشكلة، أعد تشغيل التطبيق أو الجهاز.';

  @override
  String get markedAsLastRead => 'تم التحديد كآخر موضع قراءة';

  @override
  String get bookmarkRemoved => 'تم حذف المحفوظة';

  @override
  String get copiedToClipboard => 'تم النسخ إلى الحافظة';

  @override
  String get settingsTestNotificationIn3s => 'إشعار تجريبي (بعد 3 ثوانٍ)';

  @override
  String get settingsContentNotificationIn3s =>
      'سيظهر إشعار المحتوى خلال 3 ثوانٍ';

  @override
  String settingsFailedWithError(String error) {
    return 'فشل: $error';
  }

  @override
  String get settingsBatteryGuide => 'دليل البطارية والتشغيل التلقائي';

  @override
  String get settingsBatteryGuideTitle => 'إبقاء حصن يعمل في الخلفية';

  @override
  String get settingsBatteryGuideBody =>
      '1. عطّل تحسين البطارية لتطبيق حصن.\n2. فعّل التشغيل التلقائي من إعدادات الشركة المصنعة.\n3. تأكد من السماح بالإشعارات.\n4. افتح التطبيق مرة واحدة بعد إعادة التشغيل أو التحديث.';

  @override
  String get settingsBatterySettings => 'إعدادات البطارية';

  @override
  String get settingsAutoStart => 'التشغيل التلقائي';

  @override
  String get settingsWhitelistHisn => 'إضافة حصن للاستثناء';

  @override
  String get reviewPromptTitle => 'حصن يناسبك؟';

  @override
  String get reviewPromptMessage =>
      'إذا كان حصن يساعدك على ذكر الله، تقييمك السريع يعني لنا الكثير.';

  @override
  String get reviewPromptRate => 'قيّم على المتجر';

  @override
  String get reviewPromptLater => 'لاحقاً';

  @override
  String get appSelectionSelectAll => 'تحديد الكل';

  @override
  String get appSelectionDeselectAll => 'إلغاء تحديد الكل';

  @override
  String get quranTabSurahs => 'السور';

  @override
  String get quranTabPages => 'الصفحات';

  @override
  String get quranTabJuz => 'الأجزاء';

  @override
  String quranPageLabel(int number) {
    return 'الصفحة $number';
  }

  @override
  String quranJuzLabel(int number) {
    return 'الجزء $number';
  }

  @override
  String quranHizbLabel(int number) {
    return 'الحزب $number';
  }

  @override
  String quranRubLabel(String quarter) {
    return '$quarter';
  }
}
