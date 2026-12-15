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

  @override
  String get accessKey => 'معرّف مفتاح الوصول';

  @override
  String get accountDeleted => 'تم حذف حسابك في لولو سكان السحابي.';

  @override
  String get agree => 'أوافق';

  @override
  String get allowMobileData => 'السماح باستخدام بيانات الجوال';

  @override
  String get allowMobileDataBody =>
      'النسخ الاحتياطي عبر بيانات الجوال عند عدم توفر Wi-Fi. قد يفرض مزوّد الخدمة رسوماً.';

  @override
  String get alreadyInLibrary => 'موجود في مكتبتك مسبقاً';

  @override
  String get analyzing => 'جارٍ تحليل الملفات…';

  @override
  String get appPassword => 'كلمة مرور التطبيق';

  @override
  String get areaDatabase => 'قاعدة بيانات المكتبة';

  @override
  String get areaExports => 'الملفات المُصدَّرة';

  @override
  String get areaImports => 'الأصول المستوردة';

  @override
  String get areaOriginals => 'المسوحات الأصلية';

  @override
  String get areaRendered => 'الصفحات المعدّلة';

  @override
  String get areaSignatures => 'التواقيع';

  @override
  String get areaTemp => 'الملفات المؤقتة';

  @override
  String get areaThumbs => 'الصور المصغّرة';

  @override
  String get autoSync => 'المزامنة التلقائية';

  @override
  String get autoSyncBody => 'مزامنة في الخلفية بعد كل تغيير وكل بضع ساعات.';

  @override
  String get back => 'رجوع';

  @override
  String get backingUp => 'جارٍ النسخ الاحتياطي…';

  @override
  String get backupDestination => 'وجهة النسخ الاحتياطي';

  @override
  String get backupFileShareText => 'نسخة احتياطية من لولو سكان';

  @override
  String get backupHistory => 'سجل النسخ الاحتياطي';

  @override
  String get backupNow => 'انسخ احتياطياً الآن';

  @override
  String get backupPassword => 'كلمة مرور النسخة الاحتياطية';

  @override
  String get backupPasswordWarning =>
      '8 أحرف على الأقل. بدون كلمة المرور هذه لا يمكن فتح النسخة الاحتياطية، ولا يستطيع لولو سكان استعادتها لك.';

  @override
  String get backupRestore => 'النسخ الاحتياطي والاستعادة';

  @override
  String get backupRestoreSubtitle => 'نسخ احتياطي تلقائي ومشفّر';

  @override
  String get batteryNote =>
      'قد يؤخّر أندرويد النسخ الاحتياطي في الخلفية لتوفير البطارية.';

  @override
  String get browse => 'استعراض';

  @override
  String get bucket => 'الحاوية (Bucket)';

  @override
  String get camScannerSafety =>
      'يقرأ لولو سكان نسخاً من ملفاتك فقط. لا يتم تغيير مستنداتك أو حسابك في CamScanner أبداً، ولا يطلب لولو سكان كلمة مرور CamScanner.';

  @override
  String get cancelMigrationBody =>
      'تبقى المستندات المستوردة في مكتبتك. يمكنك استيراد الملفات المتبقية لاحقاً.';

  @override
  String get chooseCamScannerFolder => 'اختر مجلد التصدير من CamScanner';

  @override
  String get chooseExportedFiles => 'اختر الملفات المُصدَّرة';

  @override
  String get chooseFiles => 'اختر ملفات';

  @override
  String get chooseFolder => 'اختر مجلداً';

  @override
  String get chooseRestorePoint => 'اختر نقطة استعادة';

  @override
  String get cleanUp => 'تنظيف';

  @override
  String get clearTemporaryFiles => 'مسح الملفات المؤقتة';

  @override
  String get clearTemporaryFilesBody =>
      'ملفات الاستيراد المؤقتة والتصديرات وذاكرة التخزين المؤقت. لا تُمس مستنداتك.';

  @override
  String get cloudConsentBody =>
      'سيرفع لولو سكان نسخاً من مستنداتك إلى الحساب السحابي الذي تختاره، فقط للنسخ الاحتياطي والمزامنة اللذين تفعّلهما. لا يُرفع شيء إلى خوادم لولو سكان إلا إذا اخترت لولو سكان السحابي. يمكنك سحب هذه الموافقة في أي وقت من الخصوصية والأمان.';

  @override
  String get cloudConsentShort => 'مطلوبة قبل رفع أي مستند';

  @override
  String get cloudConsentTitle => 'السماح برفع المستندات إلى سحابتي';

  @override
  String get cloudConsentWithdrawBody =>
      'إيقاف هذا يوقف رفع النسخ الاحتياطية والمزامنة فوراً. لا تُحذف الملفات الموجودة في سحابتك.';

  @override
  String get cloudNotConfiguredBody =>
      'لولو سكان السحابي غير مُعدّ في هذا الإصدار. كل الميزات الأخرى تعمل بدون حساب، ويمكنك النسخ الاحتياطي إلى Google Drive أو OneDrive أو Dropbox أو Box أو WebDAV أو S3 الخاص بك.';

  @override
  String get cloudOnlyDocuments => 'مستندات في السحابة فقط';

  @override
  String get cloudStorage => 'التخزين السحابي';

  @override
  String get connectAccount => 'ربط حساب';

  @override
  String get connectCloudFirst => 'اربط حساباً سحابياً أولاً';

  @override
  String get connectedAccounts => 'الحسابات المرتبطة';

  @override
  String get copyShareLink => 'نسخ رابط المشاركة';

  @override
  String get copyingFolder => 'جارٍ نسخ المجلد…';

  @override
  String get credentialsStorage => 'أين تُحفظ بيانات الدخول';

  @override
  String get credentialsStorageBody =>
      'تُحفظ رموز الدخول وكلمات المرور في Android Keystore على هذا الجهاز، وليس في النسخ الاحتياطية أو على خوادم لولو سكان.';

  @override
  String get dataAndCloud => 'البيانات والسحابة';

  @override
  String get deleteAccount => 'حذف الحساب';

  @override
  String get deleteAccountBody =>
      'سيحذف هذا حسابك في لولو سكان السحابي وكل الملفات المخزنة فيه نهائياً. تبقى المستندات على هذا الجهاز. لا يمكن التراجع عن ذلك.';

  @override
  String get deleteAccountHint => 'يحذف حسابك السحابي وملفاته';

  @override
  String get deleteAccountNeedsApi =>
      'يتطلب واجهة لولو سكان البرمجية، وهي غير مُعدّة في هذا الإصدار';

  @override
  String get destination => 'الوجهة';

  @override
  String get disconnect => 'فصل';

  @override
  String get disconnectAll => 'فصل كل الحسابات السحابية';

  @override
  String get disconnectAllBody =>
      'تُزال رموز الدخول من هذا الجهاز وتُلغى حيث يسمح المزوّد. لا تُحذف الملفات في سحابتك.';

  @override
  String get disconnectBody =>
      'سينسى لولو سكان هذا الحساب على هذا الجهاز. لا تُحذف الملفات في السحابة.';

  @override
  String get documentsLabel => 'المستندات';

  @override
  String get downloadAndShare => 'تنزيل ومشاركة';

  @override
  String get downloadForOffline => 'تنزيل للاستخدام دون اتصال';

  @override
  String get downloadedForOffline => 'متاح دون اتصال';

  @override
  String get duplicateInSelection => 'مكرر ضمن هذا الاختيار';

  @override
  String get duplicates => 'المكررات';

  @override
  String get duplicatesLabel => 'المكررات';

  @override
  String get email => 'البريد الإلكتروني';

  @override
  String get emptyFolder => 'هذا المجلد فارغ';

  @override
  String get emptyRecycleBin => 'إفراغ سلة المحذوفات';

  @override
  String get encryptBackups => 'تشفير النسخ الاحتياطية';

  @override
  String get encryptBackupsBody =>
      'AES-256 بكلمة مرورك الخاصة. مطلوب لتضمين التواقيع.';

  @override
  String get encryption => 'التشفير';

  @override
  String get encryptionOff => 'متوقف';

  @override
  String get encryptionOn => 'مُفعّل (AES-256)';

  @override
  String get endpoint => 'عنوان الخادم (Endpoint)';

  @override
  String get enterBackupPassword =>
      'أدخل كلمة المرور المستخدمة عند إنشاء هذه النسخة.';

  @override
  String get errorLog => 'سجل الأخطاء';

  @override
  String get exportBackupBody =>
      'أنشئ ملف ‎.loloscanbackup‎ واحداً يحتوي كل المستندات والمجلدات والوسوم والنصوص. كلمة المرور تشفّره بـ AES-256.';

  @override
  String get exportBackupFile => 'تصدير ملف نسخة احتياطية';

  @override
  String get exportBackupFileBody => 'ملف واحد يمكنك حفظه في أي مكان';

  @override
  String get exportThenImport => 'صدّر من التطبيق ثم استورد هنا';

  @override
  String get failedFiles => 'الملفات الفاشلة';

  @override
  String get freeUpSpace => 'تحرير مساحة';

  @override
  String get fromCloudStorage => 'من التخزين السحابي';

  @override
  String get genericExportSteps =>
      '1. افتح التطبيق الآخر واختر مستنداتك.\n2. اختر مشاركة أو تصدير كـ PDF (أو صور).\n3. اختر لولو سكان من قائمة المشاركة، أو احفظها في مجلد واختره هنا.\n\nلا تتغير ملفاتك في التطبيق الآخر.';

  @override
  String get googleDriveRecommended =>
      'يوصى باستخدام Google Drive على أندرويد. لا يرى لولو سكان إلا الملفات التي ينشئها أو التي تفتحها به.';

  @override
  String get groupImages => 'تجميع الصور في مستندات';

  @override
  String get groupImagesBody =>
      'تصبح الصور في المجلد نفسه صفحات مستند واحد، بترتيب الأسماء.';

  @override
  String get guestModeBody => 'كل شيء يعمل دون اتصال وبدون حساب.';

  @override
  String get httpsOnly => 'لا يُقبل إلا الخوادم التي تستخدم HTTPS.';

  @override
  String get iCloudNote =>
      'لا يمكن الوصول إلى iCloud Drive من أندرويد. صدّر من iPhone إلى تطبيق الملفات ثم شارك إلى لولو سكان.';

  @override
  String get ifDocumentExists => 'إذا كان المستند موجوداً';

  @override
  String get importFromCamScanner => 'نقل المستندات من CamScanner';

  @override
  String get importFromCamScannerBody =>
      'ملفات PDF والصور والمجلدات وملفات ZIP مع الحفاظ على الأسماء والترتيب';

  @override
  String get importFromCamScannerHomeBody => 'انقل مستنداتك في خطوات قليلة';

  @override
  String get importFromOtherApps => 'الاستيراد من تطبيقات أخرى';

  @override
  String get importFromOtherAppsBody =>
      'Adobe Scan وMicrosoft Lens وGenius Scan وغيرها';

  @override
  String get importToLibrary => 'استيراد إلى المكتبة';

  @override
  String get importZip => 'استيراد ZIP';

  @override
  String get includeSignatures => 'تضمين التواقيع';

  @override
  String get includeSignaturesBody => 'فقط عندما تكون النسخ الاحتياطية مشفّرة.';

  @override
  String get integrityVerified => 'تم التحقق من السلامة';

  @override
  String get integrityVerifiedBody =>
      'أُعيدت قراءة كل ملف مستورد وطابق مجموع SHA-256 الخاص به.';

  @override
  String get interruptedImport => 'توقف استيراد قبل اكتماله';

  @override
  String get keepBoth => 'الاحتفاظ بالاثنين';

  @override
  String get largestDocuments => 'أكبر المستندات';

  @override
  String get libraryRoot => 'المكتبة (المستوى الأعلى)';

  @override
  String get linkCopied => 'تم نسخ الرابط';

  @override
  String get loading => 'جارٍ التحميل…';

  @override
  String get localFirstBody =>
      'تُحفظ مستنداتك على هذا الجهاز. لا يُرفع شيء إلا إذا فعّلت النسخ الاحتياطي أو المزامنة، أو اخترت ميزة عبر الإنترنت ووافقت عليها.';

  @override
  String get localFirstTitle => 'مستنداتك تبقى على جهازك';

  @override
  String get loloScanCloud => 'لولو سكان السحابي';

  @override
  String get magicLinkBody =>
      'سنرسل إليك رابط تسجيل دخول بالبريد. لا حاجة لكلمة مرور.';

  @override
  String get massDeletionConfirm => 'احذفها';

  @override
  String get massDeletionTitle => 'حذف عدد كبير';

  @override
  String get methodCloud => 'الطريقة 3: من التخزين السحابي';

  @override
  String get methodExportFolder => 'الطريقة 2: التصدير إلى مجلد';

  @override
  String get methodShare => 'الطريقة 1: المشاركة إلى لولو سكان';

  @override
  String get migrating => 'جارٍ الاستيراد…';

  @override
  String get migrationCenter => 'مركز النقل';

  @override
  String get migrationCenterSubtitle => 'الاستيراد من CamScanner وتطبيقات أخرى';

  @override
  String get migrationHistory => 'سجل النقل';

  @override
  String get migrationReport => 'تقرير النقل';

  @override
  String get migrationWizard => 'معالج الاستيراد';

  @override
  String get moveToRecycleBin => 'نقل إلى سلة المحذوفات';

  @override
  String get neverBackedUp => 'لم يُنسخ احتياطياً بعد';

  @override
  String get noBackupsFound => 'لم يتم العثور على نسخ احتياطية في هذا الحساب';

  @override
  String get noBackupsYet => 'لا توجد نسخ احتياطية بعد';

  @override
  String get noCloudAccounts => 'لا توجد حسابات مرتبطة بعد';

  @override
  String get noCloudOnlyDocuments => 'كل المستندات موجودة على هذا الجهاز';

  @override
  String get noFoldersSelected => 'لم يتم اختيار مجلدات';

  @override
  String get noMigrationsYet => 'لا توجد عمليات استيراد بعد';

  @override
  String get noSyncYet => 'لم تتم المزامنة بعد';

  @override
  String get notABackup => 'هذا ليس ملف نسخة احتياطية صالحاً من لولو سكان.';

  @override
  String get nothingSyncedYet => 'لم تتم مزامنة شيء بعد. شغّل المزامنة أولاً.';

  @override
  String get openLibrary => 'فتح المكتبة';

  @override
  String get optimizePdfs => 'تحسين ملفات PDF';

  @override
  String get optimizePdfsBody => 'اضغط ملف PDF في نسخة جديدة. يبقى الأصل.';

  @override
  String get otherAppsNote =>
      'تستطيع معظم تطبيقات المسح مشاركة أو تصدير ملفات PDF والصور. يستوردها لولو سكان مع الحفاظ على الأسماء والترتيب والنص. لا تتغير ملفاتك في التطبيق الآخر أبداً.';

  @override
  String get otherScannerApp => 'تطبيق مسح آخر';

  @override
  String get pagesLabel => 'الصفحات';

  @override
  String get passwordRequiredHint =>
      'محمي بكلمة مرور. أعد المحاولة وأدخل كلمة المرور.';

  @override
  String get passwordRules =>
      'استخدم 8 أحرف على الأقل، وتأكد من تطابق الإدخالين.';

  @override
  String get pause => 'إيقاف مؤقت';

  @override
  String get portableBackup => 'نسخة احتياطية محمولة';

  @override
  String get preserveHierarchy => 'الحفاظ على بنية المجلدات';

  @override
  String get privacySecurity => 'الخصوصية والأمان';

  @override
  String get privacySecuritySubtitle => 'ما يغادر جهازك، وموافقاتك';

  @override
  String get quotaUnknown => 'لا يُبلغ هذا المزوّد عن المساحة المستخدمة';

  @override
  String get recommended => 'موصى به';

  @override
  String get reconnect => 'إعادة الربط';

  @override
  String get recycleBin => 'سلة المحذوفات';

  @override
  String get refresh => 'تحديث';

  @override
  String get region => 'المنطقة';

  @override
  String get removeDuplicates => 'إزالة المكررات';

  @override
  String get replaceConfirm =>
      'ستُنقل النسخ المحلية الحالية إلى سلة المحذوفات وتُستبدل بنسخ النسخة الاحتياطية. هل تريد المتابعة؟';

  @override
  String get replaceExisting => 'استبدال الموجود';

  @override
  String get replaceExistingBody => 'تنتقل النسخة الحالية إلى سلة المحذوفات';

  @override
  String get restoreFinished => 'اكتملت الاستعادة';

  @override
  String get restoreFromFile => 'الاستعادة من ملف';

  @override
  String get restoreFromFileBody => 'افتح ملف ‎.loloscanbackup‎';

  @override
  String get restorePreferences => 'استعادة تفضيلات التطبيق';

  @override
  String get restoring => 'جارٍ الاستعادة…';

  @override
  String get retryFailed => 'إعادة محاولة الملفات الفاشلة';

  @override
  String get review => 'مراجعة';

  @override
  String get schedule => 'الجدولة';

  @override
  String get scheduleAfterScan => 'بعد كل مسح';

  @override
  String get scheduleDaily => 'يومياً';

  @override
  String get scheduleHourly => 'كل ساعة';

  @override
  String get scheduleManual => 'يدوياً فقط';

  @override
  String get scheduleWeekly => 'أسبوعياً';

  @override
  String get secretKey => 'مفتاح الوصول السري';

  @override
  String get selectAll => 'تحديد الكل';

  @override
  String get selectNone => 'إلغاء التحديد';

  @override
  String get selectSourcesHint => 'اختر ملفات أو مجلداً أو ملف ZIP للاستيراد.';

  @override
  String get sendLink => 'إرسال الرابط';

  @override
  String get serverUrl => 'عنوان الخادم';

  @override
  String get setPasswordFirst => 'عيّن كلمة مرور للنسخ الاحتياطي أولاً.';

  @override
  String get shareLinkUnsupported => 'لا يوفر هذا المزوّد روابط مشاركة هنا.';

  @override
  String get sharedFiles => 'الملفات المُشارَكة';

  @override
  String get signInExpired => 'انتهت صلاحية تسجيل الدخول. أعد ربط الحساب.';

  @override
  String get signInWithApple => 'المتابعة باستخدام Apple';

  @override
  String get signInWithEmail => 'المتابعة بالبريد الإلكتروني';

  @override
  String get signInWithGoogle => 'المتابعة باستخدام Google';

  @override
  String get signOutBody => 'تبقى المستندات على هذا الجهاز';

  @override
  String get signOutEverywhere => 'تسجيل الخروج من كل الأجهزة';

  @override
  String get signedInBody => 'مسجّل الدخول إلى لولو سكان السحابي';

  @override
  String get sizeLabel => 'الحجم';

  @override
  String get skipBackupArchive =>
      'نسخة احتياطية من لولو سكان: استخدم الاستعادة بدلاً من ذلك';

  @override
  String get skipCorrupt => 'ملف تالف';

  @override
  String get skipDuplicates => 'تخطي المكررات';

  @override
  String get skipExisting => 'تخطي';

  @override
  String get skipUnreadable => 'تعذرت قراءته';

  @override
  String get skipUnsafe => 'مسار غير آمن داخل ملف ZIP';

  @override
  String get skipUnsupported => 'نوع ملف غير مدعوم';

  @override
  String get startMigration => 'بدء الاستيراد';

  @override
  String get storageManager => 'مدير التخزين';

  @override
  String get storageManagerSubtitle => 'اعرف ما يشغل المساحة وحرّرها بأمان';

  @override
  String get syncAccount => 'حساب المزامنة';

  @override
  String get syncCenter => 'مركز المزامنة';

  @override
  String get syncCenterSubtitle => 'حافظ على تحديث أجهزتك';

  @override
  String get syncChooseAccount => 'اختر حساباً للمزامنة معه';

  @override
  String get syncDeletions => 'مزامنة الحذف';

  @override
  String get syncDeletionsBody =>
      'متوقف: الحذف هنا لا يحذف النسخة السحابية أبداً. مُفعّل: يُنقل المحذوف إلى سلة المحذوفات على الأجهزة الأخرى.';

  @override
  String get syncFolders => 'المجلدات المراد مزامنتها';

  @override
  String get syncHistory => 'سجل المزامنة';

  @override
  String get syncNow => 'زامِن الآن';

  @override
  String get syncOff => 'المزامنة متوقفة';

  @override
  String get thisDevice => 'هذا الجهاز';

  @override
  String get typeDeleteToConfirm => 'اكتب DELETE أو حذف للتأكيد';

  @override
  String get uploadDocument => 'رفع مستند';

  @override
  String get useForBackup => 'استخدامه للنسخ الاحتياطي';

  @override
  String get useYourAccount => 'استخدم حسابك الخاص';

  @override
  String get username => 'اسم المستخدم';

  @override
  String get verifying => 'جارٍ التحقق…';

  @override
  String get webdavUrl => 'عنوان WebDAV';

  @override
  String get whatLeavesDevice => 'ما الذي يغادر جهازك';

  @override
  String get whatLeavesDeviceBody =>
      'النسخ الاحتياطي والمزامنة: نسخ إلى الحساب السحابي الذي اخترته. أدوات الذكاء الاصطناعي وOCR السحابي: الصفحات التي ترسلها فقط بعد موافقتك. أبداً: كلمات مرور CamScanner أو السحابة، أو رمز قفل التطبيق.';

  @override
  String get whileCharging => 'أثناء الشحن فقط';

  @override
  String get wholeLibrary => 'المكتبة بالكامل';

  @override
  String get withPassword => 'بكلمة مرور';

  @override
  String get withoutPassword => 'بدون كلمة مرور';

  @override
  String get working => 'جارٍ العمل…';

  @override
  String get wrongPassword => 'كلمة مرور خاطئة، أو تم تعديل الملف.';

  @override
  String accountsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count حسابات',
      one: 'حساب واحد',
      zero: '$count حسابات',
    );
    return '$_temp0';
  }

  @override
  String analyzeFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تحليل $count عناصر',
      one: 'تحليل عنصر واحد',
      zero: 'تحليل $count عناصر',
    );
    return '$_temp0';
  }

  @override
  String andMore(int count) {
    return '…و$count أخرى';
  }

  @override
  String backupDone(int files, String size) {
    return 'اكتمل النسخ الاحتياطي: تم رفع $files ملفات ($size)';
  }

  @override
  String backupIncomplete(int count) {
    return 'نقطة الاستعادة هذه ينقصها $count ملفات. اختر نقطة أخرى.';
  }

  @override
  String deleteAccountFailed(int code) {
    return 'تعذر حذف الحساب (خطأ $code). لم يُحذف شيء على هذا الجهاز.';
  }

  @override
  String documentsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مستندات',
      one: 'مستند واحد',
      zero: '$count مستندات',
    );
    return '$_temp0';
  }

  @override
  String documentsSelected(int selected, int total) {
    return 'تم اختيار $selected من $total مستندات';
  }

  @override
  String duplicateGroupsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مجموعات من المستندات المتطابقة',
      one: 'مجموعة واحدة من المستندات المتطابقة',
      zero: '$count مجموعات من المستندات المتطابقة',
    );
    return '$_temp0';
  }

  @override
  String duplicatesSkippedCount(int count) {
    return 'المكررات المتخطاة: $count';
  }

  @override
  String emptyRecycleBinBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'سيُحذف $count مستندات نهائياً. لا يمكن التراجع عن ذلك.',
      one: 'سيُحذف مستند واحد نهائياً. لا يمكن التراجع عن ذلك.',
      zero: 'سيُحذف $count مستندات نهائياً. لا يمكن التراجع عن ذلك.',
    );
    return '$_temp0';
  }

  @override
  String failedCount(int count) {
    return 'فشل: $count';
  }

  @override
  String freeSpace(String size) {
    return 'المساحة الحرة على الجهاز: $size';
  }

  @override
  String freeUpSpaceBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'ستبقى لـ $count مستندات مُزامنة صورها المصغّرة فقط على هذا الجهاز. تبقى في سحابتك ويمكن تنزيلها مجدداً من مركز المزامنة.',
      one: 'سيبقى للمستند المُزامن صورته المصغّرة فقط على هذا الجهاز. يبقى في سحابتك ويمكن تنزيله مجدداً من مركز المزامنة.',
      zero:
          'ستبقى لـ $count مستندات مُزامنة صورها المصغّرة فقط على هذا الجهاز. تبقى في سحابتك ويمكن تنزيلها مجدداً من مركز المزامنة.',
    );
    return '$_temp0';
  }

  @override
  String freeUpSpaceHint(int count) {
    return 'الاحتفاظ بالمستندات المُزامنة في السحابة فقط. في السحابة فقط الآن: $count';
  }

  @override
  String freedSpace(String size) {
    return 'تم تحرير $size';
  }

  @override
  String importAllHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'استيراد $count ملفات هنا',
      one: 'استيراد ملف واحد هنا',
      zero: 'استيراد $count ملفات هنا',
    );
    return '$_temp0';
  }

  @override
  String importProgressCounts(int done, int total) {
    return '$done من $total';
  }

  @override
  String importSummary(int imported, int duplicates, int failed, int skipped) {
    return 'تم استيراد $imported · مكررات $duplicates · فشل $failed · تخطي $skipped';
  }

  @override
  String importedCount(int count) {
    return 'تم الاستيراد: $count';
  }

  @override
  String keptLocal(int count) {
    return '$count بقيت على الجهاز (تغييرات غير مُزامنة)';
  }

  @override
  String lastBackup(String date) {
    return 'آخر نسخة احتياطية: $date';
  }

  @override
  String lastSignIn(String date) {
    return 'آخر تسجيل دخول: $date';
  }

  @override
  String lastSync(String date) {
    return 'آخر مزامنة: $date';
  }

  @override
  String lowStorageWarning(String size) {
    return 'لا توجد مساحة كافية. يلزم نحو $size.';
  }

  @override
  String magicLinkSent(String email) {
    return 'تحقق من $email للحصول على رابط تسجيل الدخول.';
  }

  @override
  String massDeletionBody(int count, int total) {
    return 'ستحذف هذه المزامنة $count من $total مستندات مُزامنة. غالباً ما يعني هذا حذف مجلد بالخطأ. تنتقل المستندات المحذوفة إلى سلة المحذوفات. هل تريد المتابعة؟';
  }

  @override
  String movedToRecycleBin(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'نُقلت $count مستندات إلى سلة المحذوفات',
      one: 'نُقل مستند واحد إلى سلة المحذوفات',
      zero: 'نُقلت $count مستندات إلى سلة المحذوفات',
    );
    return '$_temp0';
  }

  @override
  String nextBackup(String date) {
    return 'النسخة التالية: نحو $date';
  }

  @override
  String notConfiguredInBuild(String what) {
    return 'غير مُعدّ في هذا الإصدار ($what)';
  }

  @override
  String passwordProtectedFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'تم العثور على $count ملفات PDF محمية بكلمة مرور. سيُطلب منك إدخال كلمات المرور.',
      one: 'تم العثور على ملف PDF واحد محمي بكلمة مرور. سيُطلب منك إدخالها.',
      zero:
          'تم العثور على $count ملفات PDF محمية بكلمة مرور. سيُطلب منك إدخال كلمات المرور.',
    );
    return '$_temp0';
  }

  @override
  String preserveHierarchyBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'إنشاء $count مجلدات في مكتبتك',
      one: 'إنشاء مجلد واحد في مكتبتك',
      zero: 'إنشاء $count مجلدات في مكتبتك',
    );
    return '$_temp0';
  }

  @override
  String previewSelection(int selected, int total) {
    return 'تم اختيار $selected من $total';
  }

  @override
  String quotaUsed(String used) {
    return 'المستخدم $used';
  }

  @override
  String quotaUsedOf(String used, String total) {
    return 'المستخدم $used من $total';
  }

  @override
  String recycleBinCount(int count) {
    return '$count مستندات، تُحفظ 30 يوماً';
  }

  @override
  String removeDuplicatesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'ستُنقل $count نسخ إضافية إلى سلة المحذوفات. تُحفظ أقدم نسخة من كل مستند.',
      one: 'ستُنقل نسخة إضافية واحدة إلى سلة المحذوفات. تُحفظ أقدم نسخة من كل مستند.',
      zero:
          'ستُنقل $count نسخ إضافية إلى سلة المحذوفات. تُحفظ أقدم نسخة من كل مستند.',
    );
    return '$_temp0';
  }

  @override
  String restoreFrom(String name) {
    return 'الاستعادة من $name';
  }

  @override
  String restoreSummary(
    int restored,
    int duplicates,
    int keptBoth,
    int replaced,
    int skipped,
    int damaged,
  ) {
    return 'تمت استعادة $restored · مكررات متخطاة $duplicates · احتُفظ بالاثنين $keptBoth · مستبدلة $replaced · متخطاة $skipped · تالفة $damaged';
  }

  @override
  String scheduleLabel(String name) {
    return 'الجدولة: $name';
  }

  @override
  String skippedCount(int count) {
    return 'تم التخطي: $count';
  }

  @override
  String skippedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'سيتم تخطي $count ملفات',
      one: 'سيتم تخطي ملف واحد',
      zero: 'سيتم تخطي $count ملفات',
    );
    return '$_temp0';
  }

  @override
  String syncFailed(String error) {
    return 'فشلت المزامنة: $error';
  }

  @override
  String syncOnWith(String name) {
    return 'المزامنة مع $name';
  }

  @override
  String syncSummary(int up, int down, int conflicts) {
    return 'رُفع $up · نُزّل $down · تعارضات $conflicts';
  }

  @override
  String usedByLoloScan(String size) {
    return 'يستخدم لولو سكان $size';
  }

  @override
  String pendingChanges(int count) {
    return 'بانتظار الرفع: $count';
  }

  @override
  String get s3KeyAdvice =>
      'استخدم مفتاح وصول يقتصر على هذه الحاوية فقط. يُحفظ في Android Keystore على هذا الجهاز فقط.';

  @override
  String get csShare1Title => 'افتح CamScanner واختر المستندات';

  @override
  String get csShare1Body =>
      'اضغط مطولاً على مستند، ثم اختر كل المستندات التي تريد نقلها.';

  @override
  String get csShare2Title => 'اضغط مشاركة واختر PDF';

  @override
  String get csShare2Body =>
      'ملف PDF يحافظ على كل الصفحات وطبقة النص. اختر JPG إذا كنت تفضل صوراً منفصلة.';

  @override
  String get csShare3Title => 'اختر لولو سكان';

  @override
  String get csShare3Body =>
      'يفتح لولو سكان معالج الاستيراد ويعرض ما سيتم استيراده قبل حفظ أي شيء.';

  @override
  String get csFolder1Title => 'احفظ المستندات على جهازك';

  @override
  String get csFolder1Body =>
      'في CamScanner استخدم المشاركة أو التصدير واحفظ ملفات PDF أو الصور في مجلد، مثلاً Documents/CamScanner.';

  @override
  String get csFolder2Title => 'اختر ذلك المجلد هنا';

  @override
  String get csFolder2Body =>
      'يعمل ذلك مع الذاكرة الداخلية وبطاقة SD ووحدات USB. يطلب أندرويد السماح بالوصول إلى هذا المجلد فقط.';

  @override
  String get csFolder3Title => 'راجع واستورد';

  @override
  String get csFolder3Body =>
      'تصبح المجلدات الفرعية مجلدات في لولو سكان، ويتم اكتشاف المكررات عبر SHA-256 فلا يُستورد شيء مرتين.';

  @override
  String get csCloud1Title => 'أرسل ملفات PDF إلى سحابتك من CamScanner';

  @override
  String get csCloud1Body =>
      'شارك المستندات أو ارفعها إلى Google Drive أو OneDrive أو Dropbox.';

  @override
  String get csCloud2Title => 'استورد من التخزين السحابي';

  @override
  String get csCloud2Body =>
      'اربط الحساب نفسه في لولو سكان، وافتح المجلد واختر استيراد.';

  @override
  String get ocrLanguages => 'لغات التعرّف على النص';

  @override
  String get ocrLanguagesBody =>
      'العربية والإنجليزية تعملان دون اتصال مباشرة. تُنزَّل اللغات الأخرى فقط عند اختيارها، ويُتحقق من سلامتها، ثم تعمل دون اتصال أيضاً.';

  @override
  String get ocrLanguagesSubtitle => 'اختر لغات التعرّف ونزّلها';

  @override
  String get downloadedModels => 'النماذج المنزّلة';

  @override
  String get modelBundled => 'مضمّنة · تعمل دون اتصال';

  @override
  String get modelIntegrityFailed => 'تلف التنزيل وتم حذفه. حاول مرة أخرى.';

  @override
  String get download => 'تنزيل';

  @override
  String modelInstalled(String size) {
    return 'منزّلة · $size';
  }

  @override
  String modelAvailable(String size) {
    return 'تنزيل $size';
  }

  @override
  String downloadFailed(String error) {
    return 'فشل التنزيل: $error';
  }

  @override
  String get reviewCaptures => 'مراجعة الصفحات';

  @override
  String get reviewCapturesHint =>
      'راجع الزوايا قبل الحفظ. اضغط على صفحة لتعديل القص، واسحب لإعادة الترتيب، أو احذف ما لا تريده.';

  @override
  String get discardScanTitle => 'تجاهل هذا المسح؟';

  @override
  String discardScanBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'سيتم حذف $count صفحة غير محفوظة.',
      few: 'سيتم حذف $count صفحات غير محفوظة.',
      two: 'سيتم حذف صفحتين غير محفوظتين.',
      one: 'سيتم حذف صفحة واحدة غير محفوظة.',
    );
    return '$_temp0';
  }

  @override
  String get keepScanning => 'متابعة المسح';

  @override
  String scanSaveFailed(String error) {
    return 'تعذّر حفظ المسح: $error. صفحاتك محفوظة، ويمكنك المحاولة مرة أخرى.';
  }

  @override
  String get editPage => 'تعديل الصفحة';

  @override
  String get noCrop => 'بدون قص';

  @override
  String get noCropFillsFrame => 'الصفحة تملأ الإطار، لذلك لن يتم قصّها.';

  @override
  String get noCropNotFound =>
      'لم يتم العثور على حواف الصفحة، لذلك ستُحفظ الصورة كاملة.';
}
