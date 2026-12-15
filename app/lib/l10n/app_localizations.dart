import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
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

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'LoloScan'**
  String get appName;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get navDocuments;

  /// No description provided for @navScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get navScan;

  /// No description provided for @navTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get navTools;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @quickScan.
  ///
  /// In en, this message translates to:
  /// **'Quick scan'**
  String get quickScan;

  /// No description provided for @importImages.
  ///
  /// In en, this message translates to:
  /// **'Import images'**
  String get importImages;

  /// No description provided for @importFiles.
  ///
  /// In en, this message translates to:
  /// **'Import files'**
  String get importFiles;

  /// No description provided for @createFolder.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get createFolder;

  /// No description provided for @recentDocuments.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recentDocuments;

  /// No description provided for @favoriteDocuments.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favoriteDocuments;

  /// No description provided for @popularTools.
  ///
  /// In en, this message translates to:
  /// **'Popular PDF tools'**
  String get popularTools;

  /// No description provided for @aiAssistant.
  ///
  /// In en, this message translates to:
  /// **'AI assistant'**
  String get aiAssistant;

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storage;

  /// No description provided for @storageSummary.
  ///
  /// In en, this message translates to:
  /// **'{docs} documents · {pages} pages · {size}'**
  String storageSummary(int docs, int pages, String size);

  /// No description provided for @emptyDocumentsTitle.
  ///
  /// In en, this message translates to:
  /// **'No documents yet'**
  String get emptyDocumentsTitle;

  /// No description provided for @emptyDocumentsBody.
  ///
  /// In en, this message translates to:
  /// **'Tap the scan button to capture your first document.'**
  String get emptyDocumentsBody;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search documents and text'**
  String get search;

  /// No description provided for @allDocuments.
  ///
  /// In en, this message translates to:
  /// **'All documents'**
  String get allDocuments;

  /// No description provided for @trash.
  ///
  /// In en, this message translates to:
  /// **'Recycle bin'**
  String get trash;

  /// No description provided for @folders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get folders;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @sortUpdated.
  ///
  /// In en, this message translates to:
  /// **'Last modified'**
  String get sortUpdated;

  /// No description provided for @sortCreated.
  ///
  /// In en, this message translates to:
  /// **'Date created'**
  String get sortCreated;

  /// No description provided for @sortName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get sortName;

  /// No description provided for @sortSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get sortSize;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @move.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get move;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @deleteForever.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get deleteForever;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get export;

  /// No description provided for @favorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get favorite;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @pagesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page} other{{count} pages}}'**
  String pagesCount(int count);

  /// No description provided for @scanModeDocument.
  ///
  /// In en, this message translates to:
  /// **'Document'**
  String get scanModeDocument;

  /// No description provided for @scanModeBook.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get scanModeBook;

  /// No description provided for @scanModeIdCard.
  ///
  /// In en, this message translates to:
  /// **'ID card'**
  String get scanModeIdCard;

  /// No description provided for @scanModePassport.
  ///
  /// In en, this message translates to:
  /// **'Passport'**
  String get scanModePassport;

  /// No description provided for @scanModeReceipt.
  ///
  /// In en, this message translates to:
  /// **'Receipt'**
  String get scanModeReceipt;

  /// No description provided for @scanModeWhiteboard.
  ///
  /// In en, this message translates to:
  /// **'Whiteboard'**
  String get scanModeWhiteboard;

  /// No description provided for @scanModeBusinessCard.
  ///
  /// In en, this message translates to:
  /// **'Business card'**
  String get scanModeBusinessCard;

  /// No description provided for @scanModeQr.
  ///
  /// In en, this message translates to:
  /// **'QR / Barcode'**
  String get scanModeQr;

  /// No description provided for @scanModePhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get scanModePhoto;

  /// No description provided for @autoCapture.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get autoCapture;

  /// No description provided for @manualCapture.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get manualCapture;

  /// No description provided for @holdSteady.
  ///
  /// In en, this message translates to:
  /// **'Hold steady…'**
  String get holdSteady;

  /// No description provided for @noDocument.
  ///
  /// In en, this message translates to:
  /// **'Looking for a document'**
  String get noDocument;

  /// No description provided for @tooDark.
  ///
  /// In en, this message translates to:
  /// **'Too dark — turn on the flash'**
  String get tooDark;

  /// No description provided for @tooBlurry.
  ///
  /// In en, this message translates to:
  /// **'Image is blurry — hold still'**
  String get tooBlurry;

  /// No description provided for @idFront.
  ///
  /// In en, this message translates to:
  /// **'Scan the FRONT of the card'**
  String get idFront;

  /// No description provided for @idBack.
  ///
  /// In en, this message translates to:
  /// **'Now scan the BACK'**
  String get idBack;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @retake.
  ///
  /// In en, this message translates to:
  /// **'Retake'**
  String get retake;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @applyToAll.
  ///
  /// In en, this message translates to:
  /// **'Apply to all pages'**
  String get applyToAll;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @crop.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get crop;

  /// No description provided for @rotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get rotate;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @adjust.
  ///
  /// In en, this message translates to:
  /// **'Adjust'**
  String get adjust;

  /// No description provided for @compare.
  ///
  /// In en, this message translates to:
  /// **'Hold to compare with original'**
  String get compare;

  /// No description provided for @filter_original.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get filter_original;

  /// No description provided for @filter_autoEnhance.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get filter_autoEnhance;

  /// No description provided for @filter_magicColor.
  ///
  /// In en, this message translates to:
  /// **'Magic color'**
  String get filter_magicColor;

  /// No description provided for @filter_magicBlackWhite.
  ///
  /// In en, this message translates to:
  /// **'B&W'**
  String get filter_magicBlackWhite;

  /// No description provided for @filter_grayscale.
  ///
  /// In en, this message translates to:
  /// **'Grayscale'**
  String get filter_grayscale;

  /// No description provided for @filter_highContrast.
  ///
  /// In en, this message translates to:
  /// **'High contrast'**
  String get filter_highContrast;

  /// No description provided for @filter_bright.
  ///
  /// In en, this message translates to:
  /// **'Bright'**
  String get filter_bright;

  /// No description provided for @filter_soft.
  ///
  /// In en, this message translates to:
  /// **'Soft'**
  String get filter_soft;

  /// No description provided for @filter_clearText.
  ///
  /// In en, this message translates to:
  /// **'Clear text'**
  String get filter_clearText;

  /// No description provided for @filter_professionalDocument.
  ///
  /// In en, this message translates to:
  /// **'Pro document'**
  String get filter_professionalDocument;

  /// No description provided for @filter_receipt.
  ///
  /// In en, this message translates to:
  /// **'Receipt'**
  String get filter_receipt;

  /// No description provided for @filter_whiteboard.
  ///
  /// In en, this message translates to:
  /// **'Whiteboard'**
  String get filter_whiteboard;

  /// No description provided for @filter_photo.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get filter_photo;

  /// No description provided for @filter_night.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get filter_night;

  /// No description provided for @brightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get brightness;

  /// No description provided for @contrast.
  ///
  /// In en, this message translates to:
  /// **'Contrast'**
  String get contrast;

  /// No description provided for @saturation.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get saturation;

  /// No description provided for @exposure.
  ///
  /// In en, this message translates to:
  /// **'Exposure'**
  String get exposure;

  /// No description provided for @gamma.
  ///
  /// In en, this message translates to:
  /// **'Gamma'**
  String get gamma;

  /// No description provided for @toolMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge PDF'**
  String get toolMerge;

  /// No description provided for @toolSplit.
  ///
  /// In en, this message translates to:
  /// **'Split PDF'**
  String get toolSplit;

  /// No description provided for @toolCompress.
  ///
  /// In en, this message translates to:
  /// **'Compress PDF'**
  String get toolCompress;

  /// No description provided for @toolProtect.
  ///
  /// In en, this message translates to:
  /// **'Password protect'**
  String get toolProtect;

  /// No description provided for @toolUnlock.
  ///
  /// In en, this message translates to:
  /// **'Remove password'**
  String get toolUnlock;

  /// No description provided for @toolPdfToImages.
  ///
  /// In en, this message translates to:
  /// **'PDF to images'**
  String get toolPdfToImages;

  /// No description provided for @toolImagesToPdf.
  ///
  /// In en, this message translates to:
  /// **'Images to PDF'**
  String get toolImagesToPdf;

  /// No description provided for @toolOcr.
  ///
  /// In en, this message translates to:
  /// **'Extract text (OCR)'**
  String get toolOcr;

  /// No description provided for @toolSign.
  ///
  /// In en, this message translates to:
  /// **'Sign'**
  String get toolSign;

  /// No description provided for @toolWatermark.
  ///
  /// In en, this message translates to:
  /// **'Watermark'**
  String get toolWatermark;

  /// No description provided for @toolQr.
  ///
  /// In en, this message translates to:
  /// **'QR & barcodes'**
  String get toolQr;

  /// No description provided for @toolIdPhoto.
  ///
  /// In en, this message translates to:
  /// **'ID photo'**
  String get toolIdPhoto;

  /// No description provided for @toolPdfToWord.
  ///
  /// In en, this message translates to:
  /// **'PDF to Word'**
  String get toolPdfToWord;

  /// No description provided for @toolWordToPdf.
  ///
  /// In en, this message translates to:
  /// **'Word to PDF'**
  String get toolWordToPdf;

  /// No description provided for @toolAiChat.
  ///
  /// In en, this message translates to:
  /// **'Chat with document'**
  String get toolAiChat;

  /// No description provided for @offline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offline;

  /// No description provided for @needsCloud.
  ///
  /// In en, this message translates to:
  /// **'Needs internet'**
  String get needsCloud;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeAmoled.
  ///
  /// In en, this message translates to:
  /// **'AMOLED black'**
  String get themeAmoled;

  /// No description provided for @accentColor.
  ///
  /// In en, this message translates to:
  /// **'Accent color'**
  String get accentColor;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @security.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get security;

  /// No description provided for @appLock.
  ///
  /// In en, this message translates to:
  /// **'App lock'**
  String get appLock;

  /// No description provided for @appLockBody.
  ///
  /// In en, this message translates to:
  /// **'Require fingerprint, face or PIN to open the app'**
  String get appLockBody;

  /// No description provided for @autoLockAfter.
  ///
  /// In en, this message translates to:
  /// **'Lock after'**
  String get autoLockAfter;

  /// No description provided for @screenshotProtection.
  ///
  /// In en, this message translates to:
  /// **'Block screenshots'**
  String get screenshotProtection;

  /// No description provided for @privacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacy;

  /// No description provided for @aiConsent.
  ///
  /// In en, this message translates to:
  /// **'Allow sending documents to AI services'**
  String get aiConsent;

  /// No description provided for @aiConsentBody.
  ///
  /// In en, this message translates to:
  /// **'Off by default. When on, you are asked again before each upload.'**
  String get aiConsentBody;

  /// No description provided for @cloudBackup.
  ///
  /// In en, this message translates to:
  /// **'Cloud backup'**
  String get cloudBackup;

  /// No description provided for @wifiOnly.
  ///
  /// In en, this message translates to:
  /// **'Sync on Wi-Fi only'**
  String get wifiOnly;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @guestMode.
  ///
  /// In en, this message translates to:
  /// **'Using as guest'**
  String get guestMode;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @edition.
  ///
  /// In en, this message translates to:
  /// **'Edition'**
  String get edition;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPassword;

  /// No description provided for @passwordsDontMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords don\'t match'**
  String get passwordsDontMatch;

  /// No description provided for @enterPin.
  ///
  /// In en, this message translates to:
  /// **'Enter PIN'**
  String get enterPin;

  /// No description provided for @unlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlock;

  /// No description provided for @wrongPin.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN'**
  String get wrongPin;

  /// No description provided for @processing.
  ///
  /// In en, this message translates to:
  /// **'Processing…'**
  String get processing;

  /// No description provided for @savedTo.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get savedTo;

  /// No description provided for @estimatedSize.
  ///
  /// In en, this message translates to:
  /// **'Estimated size: {size}'**
  String estimatedSize(String size);

  /// No description provided for @openLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Open this link?'**
  String get openLinkTitle;

  /// No description provided for @openLinkBody.
  ///
  /// In en, this message translates to:
  /// **'Check the address before opening. Links from codes can be unsafe.'**
  String get openLinkBody;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @recoverSessionTitle.
  ///
  /// In en, this message translates to:
  /// **'Unfinished scan found'**
  String get recoverSessionTitle;

  /// No description provided for @recoverSessionBody.
  ///
  /// In en, this message translates to:
  /// **'Continue where you left off?'**
  String get recoverSessionBody;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @pdfPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'This PDF is password protected'**
  String get pdfPasswordRequired;

  /// No description provided for @featureNeedsCloud.
  ///
  /// In en, this message translates to:
  /// **'This feature uses an online service. Your document is only sent after you agree.'**
  String get featureNeedsCloud;

  /// No description provided for @storeName.
  ///
  /// In en, this message translates to:
  /// **'LoloScan – AI Scanner & PDF'**
  String get storeName;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Scan Smart. Live Paperless.'**
  String get tagline;

  /// No description provided for @shareMessage.
  ///
  /// In en, this message translates to:
  /// **'Shared with LoloScan'**
  String get shareMessage;

  /// No description provided for @aboutBody.
  ///
  /// In en, this message translates to:
  /// **'LoloScan scans, reads and protects your documents on your device.'**
  String get aboutBody;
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
