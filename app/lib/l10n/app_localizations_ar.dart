// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'لولو سكان';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navDocuments => 'المستندات';

  @override
  String get navScan => 'مسح';

  @override
  String get navTools => 'الأدوات';

  @override
  String get navProfile => 'حسابي';

  @override
  String get quickScan => 'مسح سريع';

  @override
  String get importImages => 'استيراد صور';

  @override
  String get importFiles => 'استيراد ملفات';

  @override
  String get createFolder => 'مجلد جديد';

  @override
  String get recentDocuments => 'الأحدث';

  @override
  String get favoriteDocuments => 'المفضلة';

  @override
  String get popularTools => 'أدوات PDF الشائعة';

  @override
  String get aiAssistant => 'المساعد الذكي';

  @override
  String get storage => 'التخزين';

  @override
  String storageSummary(int docs, int pages, String size) {
    return '$docs مستند · $pages صفحة · $size';
  }

  @override
  String get emptyDocumentsTitle => 'لا توجد مستندات بعد';

  @override
  String get emptyDocumentsBody => 'اضغط زر المسح لالتقاط أول مستند.';

  @override
  String get search => 'ابحث في المستندات والنصوص';

  @override
  String get allDocuments => 'كل المستندات';

  @override
  String get trash => 'سلة المحذوفات';

  @override
  String get folders => 'المجلدات';

  @override
  String get sortBy => 'ترتيب حسب';

  @override
  String get sortUpdated => 'آخر تعديل';

  @override
  String get sortCreated => 'تاريخ الإنشاء';

  @override
  String get sortName => 'الاسم';

  @override
  String get sortSize => 'الحجم';

  @override
  String get rename => 'إعادة تسمية';

  @override
  String get duplicate => 'نسخ';

  @override
  String get move => 'نقل';

  @override
  String get delete => 'حذف';

  @override
  String get restore => 'استعادة';

  @override
  String get deleteForever => 'حذف نهائي';

  @override
  String get share => 'مشاركة';

  @override
  String get export => 'تصدير';

  @override
  String get favorite => 'مفضلة';

  @override
  String get archive => 'أرشفة';

  @override
  String pagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صفحة',
      many: '$count صفحة',
      few: '$count صفحات',
      two: 'صفحتان',
      one: 'صفحة واحدة',
      zero: 'لا صفحات',
    );
    return '$_temp0';
  }

  @override
  String get scanModeDocument => 'مستند';

  @override
  String get scanModeBook => 'كتاب';

  @override
  String get scanModeIdCard => 'بطاقة هوية';

  @override
  String get scanModePassport => 'جواز سفر';

  @override
  String get scanModeReceipt => 'إيصال';

  @override
  String get scanModeWhiteboard => 'سبورة';

  @override
  String get scanModeBusinessCard => 'بطاقة عمل';

  @override
  String get scanModeQr => 'QR / باركود';

  @override
  String get scanModePhoto => 'صورة';

  @override
  String get autoCapture => 'تلقائي';

  @override
  String get manualCapture => 'يدوي';

  @override
  String get holdSteady => 'ثبّت الهاتف…';

  @override
  String get noDocument => 'جارٍ البحث عن مستند';

  @override
  String get tooDark => 'الإضاءة ضعيفة — شغّل الفلاش';

  @override
  String get tooBlurry => 'الصورة غير واضحة — ثبّت يدك';

  @override
  String get idFront => 'امسح الوجه الأمامي للبطاقة';

  @override
  String get idBack => 'الآن امسح الوجه الخلفي';

  @override
  String get done => 'تم';

  @override
  String get retake => 'إعادة الالتقاط';

  @override
  String get cancel => 'إلغاء';

  @override
  String get save => 'حفظ';

  @override
  String get apply => 'تطبيق';

  @override
  String get applyToAll => 'تطبيق على كل الصفحات';

  @override
  String get next => 'التالي';

  @override
  String get ok => 'حسنًا';

  @override
  String get crop => 'قص';

  @override
  String get rotate => 'تدوير';

  @override
  String get filters => 'الفلاتر';

  @override
  String get adjust => 'ضبط';

  @override
  String get compare => 'اضغط مطولًا للمقارنة مع الأصل';

  @override
  String get filter_original => 'الأصل';

  @override
  String get filter_autoEnhance => 'تلقائي';

  @override
  String get filter_magicColor => 'ألوان سحرية';

  @override
  String get filter_magicBlackWhite => 'أبيض وأسود';

  @override
  String get filter_grayscale => 'تدرج رمادي';

  @override
  String get filter_highContrast => 'تباين عالٍ';

  @override
  String get filter_bright => 'ساطع';

  @override
  String get filter_soft => 'ناعم';

  @override
  String get filter_clearText => 'نص واضح';

  @override
  String get filter_professionalDocument => 'مستند احترافي';

  @override
  String get filter_receipt => 'إيصال';

  @override
  String get filter_whiteboard => 'سبورة';

  @override
  String get filter_photo => 'صورة';

  @override
  String get filter_night => 'ليلي';

  @override
  String get brightness => 'السطوع';

  @override
  String get contrast => 'التباين';

  @override
  String get saturation => 'التشبع';

  @override
  String get exposure => 'التعريض';

  @override
  String get gamma => 'جاما';

  @override
  String get toolMerge => 'دمج PDF';

  @override
  String get toolSplit => 'تقسيم PDF';

  @override
  String get toolCompress => 'ضغط PDF';

  @override
  String get toolProtect => 'حماية بكلمة مرور';

  @override
  String get toolUnlock => 'إزالة كلمة المرور';

  @override
  String get toolPdfToImages => 'PDF إلى صور';

  @override
  String get toolImagesToPdf => 'صور إلى PDF';

  @override
  String get toolOcr => 'استخراج النص';

  @override
  String get toolSign => 'توقيع';

  @override
  String get toolWatermark => 'علامة مائية';

  @override
  String get toolQr => 'QR وباركود';

  @override
  String get toolIdPhoto => 'صورة شخصية';

  @override
  String get toolPdfToWord => 'PDF إلى Word';

  @override
  String get toolWordToPdf => 'Word إلى PDF';

  @override
  String get toolAiChat => 'محادثة مع المستند';

  @override
  String get offline => 'بدون إنترنت';

  @override
  String get needsCloud => 'يحتاج إنترنت';

  @override
  String get settings => 'الإعدادات';

  @override
  String get appearance => 'المظهر';

  @override
  String get themeSystem => 'حسب النظام';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeDark => 'داكن';

  @override
  String get themeAmoled => 'أسود AMOLED';

  @override
  String get accentColor => 'اللون المميز';

  @override
  String get language => 'اللغة';

  @override
  String get security => 'الأمان';

  @override
  String get appLock => 'قفل التطبيق';

  @override
  String get appLockBody => 'اطلب البصمة أو الوجه أو الرمز لفتح التطبيق';

  @override
  String get autoLockAfter => 'القفل بعد';

  @override
  String get screenshotProtection => 'منع لقطات الشاشة';

  @override
  String get privacy => 'الخصوصية';

  @override
  String get aiConsent => 'السماح بإرسال المستندات لخدمات الذكاء الاصطناعي';

  @override
  String get aiConsentBody =>
      'معطّل افتراضيًا. عند تفعيله ستُسأل مجددًا قبل كل رفع.';

  @override
  String get cloudBackup => 'النسخ الاحتياطي السحابي';

  @override
  String get wifiOnly => 'المزامنة عبر Wi-Fi فقط';

  @override
  String get account => 'الحساب';

  @override
  String get guestMode => 'تستخدم التطبيق كزائر';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get edition => 'الإصدار';

  @override
  String get about => 'حول التطبيق';

  @override
  String get password => 'كلمة المرور';

  @override
  String get confirmPassword => 'تأكيد كلمة المرور';

  @override
  String get passwordsDontMatch => 'كلمتا المرور غير متطابقتين';

  @override
  String get enterPin => 'أدخل الرمز';

  @override
  String get unlock => 'فتح';

  @override
  String get wrongPin => 'رمز غير صحيح';

  @override
  String get processing => 'جارٍ المعالجة…';

  @override
  String get savedTo => 'تم الحفظ';

  @override
  String estimatedSize(String size) {
    return 'الحجم المتوقع: $size';
  }

  @override
  String get openLinkTitle => 'فتح هذا الرابط؟';

  @override
  String get openLinkBody =>
      'تحقق من العنوان قبل الفتح. الروابط في الأكواد قد تكون غير آمنة.';

  @override
  String get copy => 'نسخ';

  @override
  String get copied => 'تم النسخ';

  @override
  String get recoverSessionTitle => 'يوجد مسح غير مكتمل';

  @override
  String get recoverSessionBody => 'هل تريد المتابعة من حيث توقفت؟';

  @override
  String get discard => 'تجاهل';

  @override
  String get resume => 'متابعة';

  @override
  String get pdfPasswordRequired => 'ملف PDF هذا محمي بكلمة مرور';

  @override
  String get featureNeedsCloud =>
      'هذه الميزة تستخدم خدمة عبر الإنترنت. لن يُرسل مستندك إلا بعد موافقتك.';

  @override
  String get storeName => 'لولو سكان – ماسح ذكي و PDF';

  @override
  String get tagline => 'امسح بذكاء، وعِش بلا أوراق.';

  @override
  String get shareMessage => 'تمت المشاركة عبر لولو سكان';

  @override
  String get aboutBody => 'لولو سكان يمسح مستنداتك ويقرؤها ويحميها على جهازك.';
}
