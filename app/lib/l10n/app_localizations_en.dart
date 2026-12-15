// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'LoloScan';

  @override
  String get navHome => 'Home';

  @override
  String get navDocuments => 'Documents';

  @override
  String get navScan => 'Scan';

  @override
  String get navTools => 'Tools';

  @override
  String get navProfile => 'Profile';

  @override
  String get quickScan => 'Quick scan';

  @override
  String get importImages => 'Import images';

  @override
  String get importFiles => 'Import files';

  @override
  String get createFolder => 'New folder';

  @override
  String get recentDocuments => 'Recent';

  @override
  String get favoriteDocuments => 'Favorites';

  @override
  String get popularTools => 'Popular PDF tools';

  @override
  String get aiAssistant => 'AI assistant';

  @override
  String get storage => 'Storage';

  @override
  String storageSummary(int docs, int pages, String size) {
    return '$docs documents · $pages pages · $size';
  }

  @override
  String get emptyDocumentsTitle => 'No documents yet';

  @override
  String get emptyDocumentsBody =>
      'Tap the scan button to capture your first document.';

  @override
  String get search => 'Search documents and text';

  @override
  String get allDocuments => 'All documents';

  @override
  String get trash => 'Recycle bin';

  @override
  String get folders => 'Folders';

  @override
  String get sortBy => 'Sort by';

  @override
  String get sortUpdated => 'Last modified';

  @override
  String get sortCreated => 'Date created';

  @override
  String get sortName => 'Name';

  @override
  String get sortSize => 'Size';

  @override
  String get rename => 'Rename';

  @override
  String get duplicate => 'Duplicate';

  @override
  String get move => 'Move';

  @override
  String get delete => 'Delete';

  @override
  String get restore => 'Restore';

  @override
  String get deleteForever => 'Delete permanently';

  @override
  String get share => 'Share';

  @override
  String get export => 'Export';

  @override
  String get favorite => 'Favorite';

  @override
  String get archive => 'Archive';

  @override
  String pagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String get scanModeDocument => 'Document';

  @override
  String get scanModeBook => 'Book';

  @override
  String get scanModeIdCard => 'ID card';

  @override
  String get scanModePassport => 'Passport';

  @override
  String get scanModeReceipt => 'Receipt';

  @override
  String get scanModeWhiteboard => 'Whiteboard';

  @override
  String get scanModeBusinessCard => 'Business card';

  @override
  String get scanModeQr => 'QR / Barcode';

  @override
  String get scanModePhoto => 'Photo';

  @override
  String get autoCapture => 'Auto';

  @override
  String get manualCapture => 'Manual';

  @override
  String get holdSteady => 'Hold steady…';

  @override
  String get noDocument => 'Looking for a document';

  @override
  String get tooDark => 'Too dark — turn on the flash';

  @override
  String get tooBlurry => 'Image is blurry — hold still';

  @override
  String get idFront => 'Scan the FRONT of the card';

  @override
  String get idBack => 'Now scan the BACK';

  @override
  String get done => 'Done';

  @override
  String get retake => 'Retake';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get apply => 'Apply';

  @override
  String get applyToAll => 'Apply to all pages';

  @override
  String get next => 'Next';

  @override
  String get ok => 'OK';

  @override
  String get crop => 'Crop';

  @override
  String get rotate => 'Rotate';

  @override
  String get filters => 'Filters';

  @override
  String get adjust => 'Adjust';

  @override
  String get compare => 'Hold to compare with original';

  @override
  String get filter_original => 'Original';

  @override
  String get filter_autoEnhance => 'Auto';

  @override
  String get filter_magicColor => 'Magic color';

  @override
  String get filter_magicBlackWhite => 'B&W';

  @override
  String get filter_grayscale => 'Grayscale';

  @override
  String get filter_highContrast => 'High contrast';

  @override
  String get filter_bright => 'Bright';

  @override
  String get filter_soft => 'Soft';

  @override
  String get filter_clearText => 'Clear text';

  @override
  String get filter_professionalDocument => 'Pro document';

  @override
  String get filter_receipt => 'Receipt';

  @override
  String get filter_whiteboard => 'Whiteboard';

  @override
  String get filter_photo => 'Photo';

  @override
  String get filter_night => 'Night';

  @override
  String get brightness => 'Brightness';

  @override
  String get contrast => 'Contrast';

  @override
  String get saturation => 'Saturation';

  @override
  String get exposure => 'Exposure';

  @override
  String get gamma => 'Gamma';

  @override
  String get toolMerge => 'Merge PDF';

  @override
  String get toolSplit => 'Split PDF';

  @override
  String get toolCompress => 'Compress PDF';

  @override
  String get toolProtect => 'Password protect';

  @override
  String get toolUnlock => 'Remove password';

  @override
  String get toolPdfToImages => 'PDF to images';

  @override
  String get toolImagesToPdf => 'Images to PDF';

  @override
  String get toolOcr => 'Extract text (OCR)';

  @override
  String get toolSign => 'Sign';

  @override
  String get toolWatermark => 'Watermark';

  @override
  String get toolQr => 'QR & barcodes';

  @override
  String get toolIdPhoto => 'ID photo';

  @override
  String get toolPdfToWord => 'PDF to Word';

  @override
  String get toolWordToPdf => 'Word to PDF';

  @override
  String get toolAiChat => 'Chat with document';

  @override
  String get offline => 'Offline';

  @override
  String get needsCloud => 'Needs internet';

  @override
  String get settings => 'Settings';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeAmoled => 'AMOLED black';

  @override
  String get accentColor => 'Accent color';

  @override
  String get language => 'Language';

  @override
  String get security => 'Security';

  @override
  String get appLock => 'App lock';

  @override
  String get appLockBody => 'Require fingerprint, face or PIN to open the app';

  @override
  String get autoLockAfter => 'Lock after';

  @override
  String get screenshotProtection => 'Block screenshots';

  @override
  String get privacy => 'Privacy';

  @override
  String get aiConsent => 'Allow sending documents to AI services';

  @override
  String get aiConsentBody =>
      'Off by default. When on, you are asked again before each upload.';

  @override
  String get cloudBackup => 'Cloud backup';

  @override
  String get wifiOnly => 'Sync on Wi-Fi only';

  @override
  String get account => 'Account';

  @override
  String get guestMode => 'Using as guest';

  @override
  String get signIn => 'Sign in';

  @override
  String get signOut => 'Sign out';

  @override
  String get edition => 'Edition';

  @override
  String get about => 'About';

  @override
  String get password => 'Password';

  @override
  String get confirmPassword => 'Confirm password';

  @override
  String get passwordsDontMatch => 'Passwords don\'t match';

  @override
  String get enterPin => 'Enter PIN';

  @override
  String get unlock => 'Unlock';

  @override
  String get wrongPin => 'Wrong PIN';

  @override
  String get processing => 'Processing…';

  @override
  String get savedTo => 'Saved';

  @override
  String estimatedSize(String size) {
    return 'Estimated size: $size';
  }

  @override
  String get openLinkTitle => 'Open this link?';

  @override
  String get openLinkBody =>
      'Check the address before opening. Links from codes can be unsafe.';

  @override
  String get copy => 'Copy';

  @override
  String get copied => 'Copied';

  @override
  String get recoverSessionTitle => 'Unfinished scan found';

  @override
  String get recoverSessionBody => 'Continue where you left off?';

  @override
  String get discard => 'Discard';

  @override
  String get resume => 'Resume';

  @override
  String get pdfPasswordRequired => 'This PDF is password protected';

  @override
  String get featureNeedsCloud =>
      'This feature uses an online service. Your document is only sent after you agree.';

  @override
  String get storeName => 'LoloScan – AI Scanner & PDF';

  @override
  String get tagline => 'Scan Smart. Live Paperless.';

  @override
  String get shareMessage => 'Shared with LoloScan';

  @override
  String get aboutBody =>
      'LoloScan scans, reads and protects your documents on your device.';
}
