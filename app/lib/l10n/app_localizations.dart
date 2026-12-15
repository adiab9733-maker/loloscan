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

  /// No description provided for @accessKey.
  ///
  /// In en, this message translates to:
  /// **'Access key ID'**
  String get accessKey;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Your LoloScan Cloud account was deleted.'**
  String get accountDeleted;

  /// No description provided for @agree.
  ///
  /// In en, this message translates to:
  /// **'I agree'**
  String get agree;

  /// No description provided for @allowMobileData.
  ///
  /// In en, this message translates to:
  /// **'Allow mobile data'**
  String get allowMobileData;

  /// No description provided for @allowMobileDataBody.
  ///
  /// In en, this message translates to:
  /// **'Back up over mobile data when Wi-Fi is not available. Charges from your carrier may apply.'**
  String get allowMobileDataBody;

  /// No description provided for @alreadyInLibrary.
  ///
  /// In en, this message translates to:
  /// **'Already in your library'**
  String get alreadyInLibrary;

  /// No description provided for @analyzing.
  ///
  /// In en, this message translates to:
  /// **'Analyzing files…'**
  String get analyzing;

  /// No description provided for @appPassword.
  ///
  /// In en, this message translates to:
  /// **'App password'**
  String get appPassword;

  /// No description provided for @areaDatabase.
  ///
  /// In en, this message translates to:
  /// **'Library database'**
  String get areaDatabase;

  /// No description provided for @areaExports.
  ///
  /// In en, this message translates to:
  /// **'Exports'**
  String get areaExports;

  /// No description provided for @areaImports.
  ///
  /// In en, this message translates to:
  /// **'Imported originals'**
  String get areaImports;

  /// No description provided for @areaOriginals.
  ///
  /// In en, this message translates to:
  /// **'Original scans'**
  String get areaOriginals;

  /// No description provided for @areaRendered.
  ///
  /// In en, this message translates to:
  /// **'Edited pages'**
  String get areaRendered;

  /// No description provided for @areaSignatures.
  ///
  /// In en, this message translates to:
  /// **'Signatures'**
  String get areaSignatures;

  /// No description provided for @areaTemp.
  ///
  /// In en, this message translates to:
  /// **'Temporary files'**
  String get areaTemp;

  /// No description provided for @areaThumbs.
  ///
  /// In en, this message translates to:
  /// **'Thumbnails'**
  String get areaThumbs;

  /// No description provided for @autoSync.
  ///
  /// In en, this message translates to:
  /// **'Automatic sync'**
  String get autoSync;

  /// No description provided for @autoSyncBody.
  ///
  /// In en, this message translates to:
  /// **'Sync in the background after changes and every few hours.'**
  String get autoSyncBody;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @backingUp.
  ///
  /// In en, this message translates to:
  /// **'Backing up…'**
  String get backingUp;

  /// No description provided for @backupDestination.
  ///
  /// In en, this message translates to:
  /// **'Backup destination'**
  String get backupDestination;

  /// No description provided for @backupFileShareText.
  ///
  /// In en, this message translates to:
  /// **'LoloScan backup'**
  String get backupFileShareText;

  /// No description provided for @backupHistory.
  ///
  /// In en, this message translates to:
  /// **'Backup history'**
  String get backupHistory;

  /// No description provided for @backupNow.
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get backupNow;

  /// No description provided for @backupPassword.
  ///
  /// In en, this message translates to:
  /// **'Backup password'**
  String get backupPassword;

  /// No description provided for @backupPasswordWarning.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters. Without this password the backup cannot be opened, and LoloScan cannot recover it for you.'**
  String get backupPasswordWarning;

  /// No description provided for @backupRestore.
  ///
  /// In en, this message translates to:
  /// **'Backup & Restore'**
  String get backupRestore;

  /// No description provided for @backupRestoreSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatic and encrypted backups'**
  String get backupRestoreSubtitle;

  /// No description provided for @batteryNote.
  ///
  /// In en, this message translates to:
  /// **'Android may delay background backups to save battery.'**
  String get batteryNote;

  /// No description provided for @browse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get browse;

  /// No description provided for @bucket.
  ///
  /// In en, this message translates to:
  /// **'Bucket'**
  String get bucket;

  /// No description provided for @camScannerSafety.
  ///
  /// In en, this message translates to:
  /// **'LoloScan only reads copies of your files. Your CamScanner documents and account are never changed, and LoloScan never asks for your CamScanner password.'**
  String get camScannerSafety;

  /// No description provided for @cancelMigrationBody.
  ///
  /// In en, this message translates to:
  /// **'Documents already imported stay in your library. You can start the remaining files again later.'**
  String get cancelMigrationBody;

  /// No description provided for @chooseCamScannerFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose the CamScanner export folder'**
  String get chooseCamScannerFolder;

  /// No description provided for @chooseExportedFiles.
  ///
  /// In en, this message translates to:
  /// **'Choose exported files'**
  String get chooseExportedFiles;

  /// No description provided for @chooseFiles.
  ///
  /// In en, this message translates to:
  /// **'Choose files'**
  String get chooseFiles;

  /// No description provided for @chooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get chooseFolder;

  /// No description provided for @chooseRestorePoint.
  ///
  /// In en, this message translates to:
  /// **'Choose a restore point'**
  String get chooseRestorePoint;

  /// No description provided for @cleanUp.
  ///
  /// In en, this message translates to:
  /// **'Clean up'**
  String get cleanUp;

  /// No description provided for @clearTemporaryFiles.
  ///
  /// In en, this message translates to:
  /// **'Clear temporary files'**
  String get clearTemporaryFiles;

  /// No description provided for @clearTemporaryFilesBody.
  ///
  /// In en, this message translates to:
  /// **'Import staging, exports and cache. Your documents are not touched.'**
  String get clearTemporaryFilesBody;

  /// No description provided for @cloudConsentBody.
  ///
  /// In en, this message translates to:
  /// **'LoloScan will upload copies of your documents to the cloud account you choose, only for backup and sync that you turn on. Nothing is uploaded to LoloScan servers unless you choose LoloScan Cloud. You can withdraw this at any time in Privacy & Security.'**
  String get cloudConsentBody;

  /// No description provided for @cloudConsentShort.
  ///
  /// In en, this message translates to:
  /// **'Required before any document is uploaded'**
  String get cloudConsentShort;

  /// No description provided for @cloudConsentTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow uploading documents to my cloud'**
  String get cloudConsentTitle;

  /// No description provided for @cloudConsentWithdrawBody.
  ///
  /// In en, this message translates to:
  /// **'Turning this off stops backup and sync uploads right away. Files already in your cloud are not deleted.'**
  String get cloudConsentWithdrawBody;

  /// No description provided for @cloudNotConfiguredBody.
  ///
  /// In en, this message translates to:
  /// **'LoloScan Cloud is not configured in this build. Everything else works without an account, and you can back up to your own Google Drive, OneDrive, Dropbox, Box, WebDAV or S3 storage.'**
  String get cloudNotConfiguredBody;

  /// No description provided for @cloudOnlyDocuments.
  ///
  /// In en, this message translates to:
  /// **'Cloud-only documents'**
  String get cloudOnlyDocuments;

  /// No description provided for @cloudStorage.
  ///
  /// In en, this message translates to:
  /// **'Cloud Storage'**
  String get cloudStorage;

  /// No description provided for @connectAccount.
  ///
  /// In en, this message translates to:
  /// **'Connect account'**
  String get connectAccount;

  /// No description provided for @connectCloudFirst.
  ///
  /// In en, this message translates to:
  /// **'Connect a cloud account first'**
  String get connectCloudFirst;

  /// No description provided for @connectedAccounts.
  ///
  /// In en, this message translates to:
  /// **'Connected accounts'**
  String get connectedAccounts;

  /// No description provided for @copyShareLink.
  ///
  /// In en, this message translates to:
  /// **'Copy share link'**
  String get copyShareLink;

  /// No description provided for @copyingFolder.
  ///
  /// In en, this message translates to:
  /// **'Copying folder…'**
  String get copyingFolder;

  /// No description provided for @credentialsStorage.
  ///
  /// In en, this message translates to:
  /// **'Where sign-ins are kept'**
  String get credentialsStorage;

  /// No description provided for @credentialsStorageBody.
  ///
  /// In en, this message translates to:
  /// **'Cloud tokens and passwords are kept in the Android Keystore on this device, never in backups or on LoloScan servers.'**
  String get credentialsStorageBody;

  /// No description provided for @dataAndCloud.
  ///
  /// In en, this message translates to:
  /// **'Data & Cloud'**
  String get dataAndCloud;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your LoloScan Cloud account and every file stored in it. Documents on this device stay. This cannot be undone.'**
  String get deleteAccountBody;

  /// No description provided for @deleteAccountHint.
  ///
  /// In en, this message translates to:
  /// **'Removes your cloud account and its files'**
  String get deleteAccountHint;

  /// No description provided for @deleteAccountNeedsApi.
  ///
  /// In en, this message translates to:
  /// **'Needs the LoloScan API, which is not configured in this build'**
  String get deleteAccountNeedsApi;

  /// No description provided for @destination.
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get destination;

  /// No description provided for @disconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnect;

  /// No description provided for @disconnectAll.
  ///
  /// In en, this message translates to:
  /// **'Disconnect all cloud accounts'**
  String get disconnectAll;

  /// No description provided for @disconnectAllBody.
  ///
  /// In en, this message translates to:
  /// **'Sign-in tokens are removed from this device and revoked where the provider allows. Files in your cloud are not deleted.'**
  String get disconnectAllBody;

  /// No description provided for @disconnectBody.
  ///
  /// In en, this message translates to:
  /// **'LoloScan will forget this account on this device. Files in the cloud are not deleted.'**
  String get disconnectBody;

  /// No description provided for @documentsLabel.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get documentsLabel;

  /// No description provided for @downloadAndShare.
  ///
  /// In en, this message translates to:
  /// **'Download and share'**
  String get downloadAndShare;

  /// No description provided for @downloadForOffline.
  ///
  /// In en, this message translates to:
  /// **'Download for offline use'**
  String get downloadForOffline;

  /// No description provided for @downloadedForOffline.
  ///
  /// In en, this message translates to:
  /// **'Available offline'**
  String get downloadedForOffline;

  /// No description provided for @duplicateInSelection.
  ///
  /// In en, this message translates to:
  /// **'Duplicate within this selection'**
  String get duplicateInSelection;

  /// No description provided for @duplicates.
  ///
  /// In en, this message translates to:
  /// **'Duplicates'**
  String get duplicates;

  /// No description provided for @duplicatesLabel.
  ///
  /// In en, this message translates to:
  /// **'Duplicates'**
  String get duplicatesLabel;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @emptyFolder.
  ///
  /// In en, this message translates to:
  /// **'This folder is empty'**
  String get emptyFolder;

  /// No description provided for @emptyRecycleBin.
  ///
  /// In en, this message translates to:
  /// **'Empty recycle bin'**
  String get emptyRecycleBin;

  /// No description provided for @encryptBackups.
  ///
  /// In en, this message translates to:
  /// **'Encrypt backups'**
  String get encryptBackups;

  /// No description provided for @encryptBackupsBody.
  ///
  /// In en, this message translates to:
  /// **'AES-256 with your own password. Needed to include signatures.'**
  String get encryptBackupsBody;

  /// No description provided for @encryption.
  ///
  /// In en, this message translates to:
  /// **'Encryption'**
  String get encryption;

  /// No description provided for @encryptionOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get encryptionOff;

  /// No description provided for @encryptionOn.
  ///
  /// In en, this message translates to:
  /// **'On (AES-256)'**
  String get encryptionOn;

  /// No description provided for @endpoint.
  ///
  /// In en, this message translates to:
  /// **'Endpoint URL'**
  String get endpoint;

  /// No description provided for @enterBackupPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter the password used when this backup was made.'**
  String get enterBackupPassword;

  /// No description provided for @errorLog.
  ///
  /// In en, this message translates to:
  /// **'Error log'**
  String get errorLog;

  /// No description provided for @exportBackupBody.
  ///
  /// In en, this message translates to:
  /// **'Create one .loloscanbackup file with all documents, folders, tags and text. A password encrypts it with AES-256.'**
  String get exportBackupBody;

  /// No description provided for @exportBackupFile.
  ///
  /// In en, this message translates to:
  /// **'Export backup file'**
  String get exportBackupFile;

  /// No description provided for @exportBackupFileBody.
  ///
  /// In en, this message translates to:
  /// **'A single file you can keep anywhere'**
  String get exportBackupFileBody;

  /// No description provided for @exportThenImport.
  ///
  /// In en, this message translates to:
  /// **'Export from the app, then import here'**
  String get exportThenImport;

  /// No description provided for @failedFiles.
  ///
  /// In en, this message translates to:
  /// **'Failed files'**
  String get failedFiles;

  /// No description provided for @freeUpSpace.
  ///
  /// In en, this message translates to:
  /// **'Free up space'**
  String get freeUpSpace;

  /// No description provided for @fromCloudStorage.
  ///
  /// In en, this message translates to:
  /// **'From cloud storage'**
  String get fromCloudStorage;

  /// No description provided for @genericExportSteps.
  ///
  /// In en, this message translates to:
  /// **'1. Open the other app and select your documents.\n2. Choose Share or Export as PDF (or images).\n3. Pick LoloScan from the share sheet, or save to a folder and choose it here.\n\nYour files in the other app are not changed.'**
  String get genericExportSteps;

  /// No description provided for @googleDriveRecommended.
  ///
  /// In en, this message translates to:
  /// **'Google Drive is recommended on Android. LoloScan only sees the files it creates or that you open with it.'**
  String get googleDriveRecommended;

  /// No description provided for @groupImages.
  ///
  /// In en, this message translates to:
  /// **'Group images into documents'**
  String get groupImages;

  /// No description provided for @groupImagesBody.
  ///
  /// In en, this message translates to:
  /// **'Images in the same folder become pages of one document, in name order.'**
  String get groupImagesBody;

  /// No description provided for @guestModeBody.
  ///
  /// In en, this message translates to:
  /// **'Everything works offline without an account.'**
  String get guestModeBody;

  /// No description provided for @httpsOnly.
  ///
  /// In en, this message translates to:
  /// **'Only HTTPS servers are accepted.'**
  String get httpsOnly;

  /// No description provided for @iCloudNote.
  ///
  /// In en, this message translates to:
  /// **'iCloud Drive has no Android access. Export from iPhone to Files, then share to LoloScan.'**
  String get iCloudNote;

  /// No description provided for @ifDocumentExists.
  ///
  /// In en, this message translates to:
  /// **'If a document already exists'**
  String get ifDocumentExists;

  /// No description provided for @importFromCamScanner.
  ///
  /// In en, this message translates to:
  /// **'Import from CamScanner'**
  String get importFromCamScanner;

  /// No description provided for @importFromCamScannerBody.
  ///
  /// In en, this message translates to:
  /// **'PDFs, images, folders and ZIP exports, with names and order kept'**
  String get importFromCamScannerBody;

  /// No description provided for @importFromCamScannerHomeBody.
  ///
  /// In en, this message translates to:
  /// **'Bring your documents over in a few steps'**
  String get importFromCamScannerHomeBody;

  /// No description provided for @importFromOtherApps.
  ///
  /// In en, this message translates to:
  /// **'Import from other apps'**
  String get importFromOtherApps;

  /// No description provided for @importFromOtherAppsBody.
  ///
  /// In en, this message translates to:
  /// **'Adobe Scan, Microsoft Lens, Genius Scan and more'**
  String get importFromOtherAppsBody;

  /// No description provided for @importToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Import to library'**
  String get importToLibrary;

  /// No description provided for @importZip.
  ///
  /// In en, this message translates to:
  /// **'Import ZIP'**
  String get importZip;

  /// No description provided for @includeSignatures.
  ///
  /// In en, this message translates to:
  /// **'Include signatures'**
  String get includeSignatures;

  /// No description provided for @includeSignaturesBody.
  ///
  /// In en, this message translates to:
  /// **'Only when backups are encrypted.'**
  String get includeSignaturesBody;

  /// No description provided for @integrityVerified.
  ///
  /// In en, this message translates to:
  /// **'Integrity verified'**
  String get integrityVerified;

  /// No description provided for @integrityVerifiedBody.
  ///
  /// In en, this message translates to:
  /// **'Every imported file was re-read and matched its SHA-256 checksum.'**
  String get integrityVerifiedBody;

  /// No description provided for @interruptedImport.
  ///
  /// In en, this message translates to:
  /// **'An import was interrupted'**
  String get interruptedImport;

  /// No description provided for @keepBoth.
  ///
  /// In en, this message translates to:
  /// **'Keep both'**
  String get keepBoth;

  /// No description provided for @largestDocuments.
  ///
  /// In en, this message translates to:
  /// **'Largest documents'**
  String get largestDocuments;

  /// No description provided for @libraryRoot.
  ///
  /// In en, this message translates to:
  /// **'Library (top level)'**
  String get libraryRoot;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @localFirstBody.
  ///
  /// In en, this message translates to:
  /// **'Your documents are stored on this device. Nothing is uploaded unless you turn on backup or sync, or you choose an online feature and agree to it.'**
  String get localFirstBody;

  /// No description provided for @localFirstTitle.
  ///
  /// In en, this message translates to:
  /// **'Your documents stay on your device'**
  String get localFirstTitle;

  /// No description provided for @loloScanCloud.
  ///
  /// In en, this message translates to:
  /// **'LoloScan Cloud'**
  String get loloScanCloud;

  /// No description provided for @magicLinkBody.
  ///
  /// In en, this message translates to:
  /// **'We will email you a sign-in link. No password needed.'**
  String get magicLinkBody;

  /// No description provided for @massDeletionConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete them'**
  String get massDeletionConfirm;

  /// No description provided for @massDeletionTitle.
  ///
  /// In en, this message translates to:
  /// **'Many deletions'**
  String get massDeletionTitle;

  /// No description provided for @methodCloud.
  ///
  /// In en, this message translates to:
  /// **'Method 3: from cloud storage'**
  String get methodCloud;

  /// No description provided for @methodExportFolder.
  ///
  /// In en, this message translates to:
  /// **'Method 2: export to a folder'**
  String get methodExportFolder;

  /// No description provided for @methodShare.
  ///
  /// In en, this message translates to:
  /// **'Method 1: share to LoloScan'**
  String get methodShare;

  /// No description provided for @migrating.
  ///
  /// In en, this message translates to:
  /// **'Importing…'**
  String get migrating;

  /// No description provided for @migrationCenter.
  ///
  /// In en, this message translates to:
  /// **'Migration Center'**
  String get migrationCenter;

  /// No description provided for @migrationCenterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Import from CamScanner and other apps'**
  String get migrationCenterSubtitle;

  /// No description provided for @migrationHistory.
  ///
  /// In en, this message translates to:
  /// **'Migration history'**
  String get migrationHistory;

  /// No description provided for @migrationReport.
  ///
  /// In en, this message translates to:
  /// **'Migration report'**
  String get migrationReport;

  /// No description provided for @migrationWizard.
  ///
  /// In en, this message translates to:
  /// **'Import wizard'**
  String get migrationWizard;

  /// No description provided for @moveToRecycleBin.
  ///
  /// In en, this message translates to:
  /// **'Move to recycle bin'**
  String get moveToRecycleBin;

  /// No description provided for @neverBackedUp.
  ///
  /// In en, this message translates to:
  /// **'Not backed up yet'**
  String get neverBackedUp;

  /// No description provided for @noBackupsFound.
  ///
  /// In en, this message translates to:
  /// **'No backups found in this account'**
  String get noBackupsFound;

  /// No description provided for @noBackupsYet.
  ///
  /// In en, this message translates to:
  /// **'No backups yet'**
  String get noBackupsYet;

  /// No description provided for @noCloudAccounts.
  ///
  /// In en, this message translates to:
  /// **'No accounts connected yet'**
  String get noCloudAccounts;

  /// No description provided for @noCloudOnlyDocuments.
  ///
  /// In en, this message translates to:
  /// **'All documents are on this device'**
  String get noCloudOnlyDocuments;

  /// No description provided for @noFoldersSelected.
  ///
  /// In en, this message translates to:
  /// **'No folders selected'**
  String get noFoldersSelected;

  /// No description provided for @noMigrationsYet.
  ///
  /// In en, this message translates to:
  /// **'No imports yet'**
  String get noMigrationsYet;

  /// No description provided for @noSyncYet.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get noSyncYet;

  /// No description provided for @notABackup.
  ///
  /// In en, this message translates to:
  /// **'This is not a valid LoloScan backup.'**
  String get notABackup;

  /// No description provided for @nothingSyncedYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing is synced yet. Run a sync first.'**
  String get nothingSyncedYet;

  /// No description provided for @openLibrary.
  ///
  /// In en, this message translates to:
  /// **'Open library'**
  String get openLibrary;

  /// No description provided for @optimizePdfs.
  ///
  /// In en, this message translates to:
  /// **'Optimize PDFs'**
  String get optimizePdfs;

  /// No description provided for @optimizePdfsBody.
  ///
  /// In en, this message translates to:
  /// **'Compress a PDF into a new copy. The original stays.'**
  String get optimizePdfsBody;

  /// No description provided for @otherAppsNote.
  ///
  /// In en, this message translates to:
  /// **'Most scanner apps can share or export PDFs and images. LoloScan imports them with names, order and text kept. Your files in the other app are never changed.'**
  String get otherAppsNote;

  /// No description provided for @otherScannerApp.
  ///
  /// In en, this message translates to:
  /// **'Another scanner app'**
  String get otherScannerApp;

  /// No description provided for @pagesLabel.
  ///
  /// In en, this message translates to:
  /// **'Pages'**
  String get pagesLabel;

  /// No description provided for @passwordRequiredHint.
  ///
  /// In en, this message translates to:
  /// **'Password protected. Retry and enter its password.'**
  String get passwordRequiredHint;

  /// No description provided for @passwordRules.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters, and make both entries match.'**
  String get passwordRules;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @portableBackup.
  ///
  /// In en, this message translates to:
  /// **'Portable backup'**
  String get portableBackup;

  /// No description provided for @preserveHierarchy.
  ///
  /// In en, this message translates to:
  /// **'Keep folder structure'**
  String get preserveHierarchy;

  /// No description provided for @privacySecurity.
  ///
  /// In en, this message translates to:
  /// **'Privacy & Security'**
  String get privacySecurity;

  /// No description provided for @privacySecuritySubtitle.
  ///
  /// In en, this message translates to:
  /// **'What leaves your device, and your consents'**
  String get privacySecuritySubtitle;

  /// No description provided for @quotaUnknown.
  ///
  /// In en, this message translates to:
  /// **'Storage use not reported by this provider'**
  String get quotaUnknown;

  /// No description provided for @recommended.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get recommended;

  /// No description provided for @reconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get reconnect;

  /// No description provided for @recycleBin.
  ///
  /// In en, this message translates to:
  /// **'Recycle bin'**
  String get recycleBin;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @region.
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get region;

  /// No description provided for @removeDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Remove duplicates'**
  String get removeDuplicates;

  /// No description provided for @replaceConfirm.
  ///
  /// In en, this message translates to:
  /// **'The current local copies will be moved to the recycle bin and replaced by the backup versions. Continue?'**
  String get replaceConfirm;

  /// No description provided for @replaceExisting.
  ///
  /// In en, this message translates to:
  /// **'Replace existing'**
  String get replaceExisting;

  /// No description provided for @replaceExistingBody.
  ///
  /// In en, this message translates to:
  /// **'The current copy moves to the recycle bin'**
  String get replaceExistingBody;

  /// No description provided for @restoreFinished.
  ///
  /// In en, this message translates to:
  /// **'Restore finished'**
  String get restoreFinished;

  /// No description provided for @restoreFromFile.
  ///
  /// In en, this message translates to:
  /// **'Restore from file'**
  String get restoreFromFile;

  /// No description provided for @restoreFromFileBody.
  ///
  /// In en, this message translates to:
  /// **'Open a .loloscanbackup file'**
  String get restoreFromFileBody;

  /// No description provided for @restorePreferences.
  ///
  /// In en, this message translates to:
  /// **'Restore app preferences'**
  String get restorePreferences;

  /// No description provided for @restoring.
  ///
  /// In en, this message translates to:
  /// **'Restoring…'**
  String get restoring;

  /// No description provided for @retryFailed.
  ///
  /// In en, this message translates to:
  /// **'Retry failed files'**
  String get retryFailed;

  /// No description provided for @review.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get review;

  /// No description provided for @schedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get schedule;

  /// No description provided for @scheduleAfterScan.
  ///
  /// In en, this message translates to:
  /// **'After each scan'**
  String get scheduleAfterScan;

  /// No description provided for @scheduleDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get scheduleDaily;

  /// No description provided for @scheduleHourly.
  ///
  /// In en, this message translates to:
  /// **'Hourly'**
  String get scheduleHourly;

  /// No description provided for @scheduleManual.
  ///
  /// In en, this message translates to:
  /// **'Manual only'**
  String get scheduleManual;

  /// No description provided for @scheduleWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get scheduleWeekly;

  /// No description provided for @secretKey.
  ///
  /// In en, this message translates to:
  /// **'Secret access key'**
  String get secretKey;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @selectNone.
  ///
  /// In en, this message translates to:
  /// **'Select none'**
  String get selectNone;

  /// No description provided for @selectSourcesHint.
  ///
  /// In en, this message translates to:
  /// **'Choose files, a folder or a ZIP to import.'**
  String get selectSourcesHint;

  /// No description provided for @sendLink.
  ///
  /// In en, this message translates to:
  /// **'Send link'**
  String get sendLink;

  /// No description provided for @serverUrl.
  ///
  /// In en, this message translates to:
  /// **'Server URL'**
  String get serverUrl;

  /// No description provided for @setPasswordFirst.
  ///
  /// In en, this message translates to:
  /// **'Set a backup password first.'**
  String get setPasswordFirst;

  /// No description provided for @shareLinkUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This provider does not offer share links here.'**
  String get shareLinkUnsupported;

  /// No description provided for @sharedFiles.
  ///
  /// In en, this message translates to:
  /// **'Shared files'**
  String get sharedFiles;

  /// No description provided for @signInExpired.
  ///
  /// In en, this message translates to:
  /// **'Sign-in expired. Reconnect the account.'**
  String get signInExpired;

  /// No description provided for @signInWithApple.
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get signInWithApple;

  /// No description provided for @signInWithEmail.
  ///
  /// In en, this message translates to:
  /// **'Continue with email'**
  String get signInWithEmail;

  /// No description provided for @signInWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get signInWithGoogle;

  /// No description provided for @signOutBody.
  ///
  /// In en, this message translates to:
  /// **'Documents on this device stay'**
  String get signOutBody;

  /// No description provided for @signOutEverywhere.
  ///
  /// In en, this message translates to:
  /// **'Sign out on all devices'**
  String get signOutEverywhere;

  /// No description provided for @signedInBody.
  ///
  /// In en, this message translates to:
  /// **'Signed in to LoloScan Cloud'**
  String get signedInBody;

  /// No description provided for @sizeLabel.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get sizeLabel;

  /// No description provided for @skipBackupArchive.
  ///
  /// In en, this message translates to:
  /// **'LoloScan backup: use Restore instead'**
  String get skipBackupArchive;

  /// No description provided for @skipCorrupt.
  ///
  /// In en, this message translates to:
  /// **'Damaged file'**
  String get skipCorrupt;

  /// No description provided for @skipDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Skip duplicates'**
  String get skipDuplicates;

  /// No description provided for @skipExisting.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skipExisting;

  /// No description provided for @skipUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Could not be read'**
  String get skipUnreadable;

  /// No description provided for @skipUnsafe.
  ///
  /// In en, this message translates to:
  /// **'Unsafe path inside ZIP'**
  String get skipUnsafe;

  /// No description provided for @skipUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Unsupported file type'**
  String get skipUnsupported;

  /// No description provided for @startMigration.
  ///
  /// In en, this message translates to:
  /// **'Start import'**
  String get startMigration;

  /// No description provided for @storageManager.
  ///
  /// In en, this message translates to:
  /// **'Storage Manager'**
  String get storageManager;

  /// No description provided for @storageManagerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'See what uses space and free it safely'**
  String get storageManagerSubtitle;

  /// No description provided for @syncAccount.
  ///
  /// In en, this message translates to:
  /// **'Sync account'**
  String get syncAccount;

  /// No description provided for @syncCenter.
  ///
  /// In en, this message translates to:
  /// **'Sync Center'**
  String get syncCenter;

  /// No description provided for @syncCenterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep your devices up to date'**
  String get syncCenterSubtitle;

  /// No description provided for @syncChooseAccount.
  ///
  /// In en, this message translates to:
  /// **'Choose an account to sync with'**
  String get syncChooseAccount;

  /// No description provided for @syncDeletions.
  ///
  /// In en, this message translates to:
  /// **'Sync deletions'**
  String get syncDeletions;

  /// No description provided for @syncDeletionsBody.
  ///
  /// In en, this message translates to:
  /// **'Off: deleting here never deletes the cloud copy. On: deletions move to the recycle bin on other devices.'**
  String get syncDeletionsBody;

  /// No description provided for @syncFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders to sync'**
  String get syncFolders;

  /// No description provided for @syncHistory.
  ///
  /// In en, this message translates to:
  /// **'Sync history'**
  String get syncHistory;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @syncOff.
  ///
  /// In en, this message translates to:
  /// **'Sync is off'**
  String get syncOff;

  /// No description provided for @thisDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get thisDevice;

  /// No description provided for @typeDeleteToConfirm.
  ///
  /// In en, this message translates to:
  /// **'Type DELETE to confirm'**
  String get typeDeleteToConfirm;

  /// No description provided for @uploadDocument.
  ///
  /// In en, this message translates to:
  /// **'Upload a document'**
  String get uploadDocument;

  /// No description provided for @useForBackup.
  ///
  /// In en, this message translates to:
  /// **'Use for backup'**
  String get useForBackup;

  /// No description provided for @useYourAccount.
  ///
  /// In en, this message translates to:
  /// **'Use your own account'**
  String get useYourAccount;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @verifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying…'**
  String get verifying;

  /// No description provided for @webdavUrl.
  ///
  /// In en, this message translates to:
  /// **'WebDAV URL'**
  String get webdavUrl;

  /// No description provided for @whatLeavesDevice.
  ///
  /// In en, this message translates to:
  /// **'What leaves your device'**
  String get whatLeavesDevice;

  /// No description provided for @whatLeavesDeviceBody.
  ///
  /// In en, this message translates to:
  /// **'Backup and sync: copies to the cloud account you chose. AI tools and cloud OCR: only the pages you send, after you agree. Never: your CamScanner or cloud passwords, or the app lock PIN.'**
  String get whatLeavesDeviceBody;

  /// No description provided for @whileCharging.
  ///
  /// In en, this message translates to:
  /// **'Only while charging'**
  String get whileCharging;

  /// No description provided for @wholeLibrary.
  ///
  /// In en, this message translates to:
  /// **'Whole library'**
  String get wholeLibrary;

  /// No description provided for @withPassword.
  ///
  /// In en, this message translates to:
  /// **'With password'**
  String get withPassword;

  /// No description provided for @withoutPassword.
  ///
  /// In en, this message translates to:
  /// **'Without password'**
  String get withoutPassword;

  /// No description provided for @working.
  ///
  /// In en, this message translates to:
  /// **'Working…'**
  String get working;

  /// No description provided for @wrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Wrong password, or the file was changed.'**
  String get wrongPassword;

  /// No description provided for @accountsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 account} other{{count} accounts}}'**
  String accountsCount(int count);

  /// No description provided for @analyzeFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Analyze 1 item} other{Analyze {count} items}}'**
  String analyzeFiles(int count);

  /// No description provided for @andMore.
  ///
  /// In en, this message translates to:
  /// **'…and {count} more'**
  String andMore(int count);

  /// No description provided for @backupDone.
  ///
  /// In en, this message translates to:
  /// **'Backup finished: {files} files uploaded ({size})'**
  String backupDone(int files, String size);

  /// No description provided for @backupIncomplete.
  ///
  /// In en, this message translates to:
  /// **'This restore point is missing {count} files. Choose another one.'**
  String backupIncomplete(int count);

  /// No description provided for @deleteAccountFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the account (error {code}). Nothing was deleted on this device.'**
  String deleteAccountFailed(int code);

  /// No description provided for @documentsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 document} other{{count} documents}}'**
  String documentsCount(int count);

  /// No description provided for @documentsSelected.
  ///
  /// In en, this message translates to:
  /// **'{selected} of {total} documents selected'**
  String documentsSelected(int selected, int total);

  /// No description provided for @duplicateGroupsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 group of identical documents} other{{count} groups of identical documents}}'**
  String duplicateGroupsCount(int count);

  /// No description provided for @duplicatesSkippedCount.
  ///
  /// In en, this message translates to:
  /// **'Duplicates skipped: {count}'**
  String duplicatesSkippedCount(int count);

  /// No description provided for @emptyRecycleBinBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 document will be deleted permanently. This cannot be undone.} other{{count} documents will be deleted permanently. This cannot be undone.}}'**
  String emptyRecycleBinBody(int count);

  /// No description provided for @failedCount.
  ///
  /// In en, this message translates to:
  /// **'Failed: {count}'**
  String failedCount(int count);

  /// No description provided for @freeSpace.
  ///
  /// In en, this message translates to:
  /// **'Free on device: {size}'**
  String freeSpace(String size);

  /// No description provided for @freeUpSpaceBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 synced document will keep only its thumbnail on this device. It stays in your cloud and downloads again when you open it from Sync Center.} other{{count} synced documents will keep only their thumbnails on this device. They stay in your cloud and download again from Sync Center.}}'**
  String freeUpSpaceBody(int count);

  /// No description provided for @freeUpSpaceHint.
  ///
  /// In en, this message translates to:
  /// **'Keep synced documents in the cloud only. Cloud-only now: {count}'**
  String freeUpSpaceHint(int count);

  /// No description provided for @freedSpace.
  ///
  /// In en, this message translates to:
  /// **'Freed {size}'**
  String freedSpace(String size);

  /// No description provided for @importAllHere.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Import 1 file here} other{Import {count} files here}}'**
  String importAllHere(int count);

  /// No description provided for @importProgressCounts.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String importProgressCounts(int done, int total);

  /// No description provided for @importSummary.
  ///
  /// In en, this message translates to:
  /// **'Imported {imported} · duplicates {duplicates} · failed {failed} · skipped {skipped}'**
  String importSummary(int imported, int duplicates, int failed, int skipped);

  /// No description provided for @importedCount.
  ///
  /// In en, this message translates to:
  /// **'Imported: {count}'**
  String importedCount(int count);

  /// No description provided for @keptLocal.
  ///
  /// In en, this message translates to:
  /// **'{count} kept on device (unsynced changes)'**
  String keptLocal(int count);

  /// No description provided for @lastBackup.
  ///
  /// In en, this message translates to:
  /// **'Last backup: {date}'**
  String lastBackup(String date);

  /// No description provided for @lastSignIn.
  ///
  /// In en, this message translates to:
  /// **'Last sign-in: {date}'**
  String lastSignIn(String date);

  /// No description provided for @lastSync.
  ///
  /// In en, this message translates to:
  /// **'Last sync: {date}'**
  String lastSync(String date);

  /// No description provided for @lowStorageWarning.
  ///
  /// In en, this message translates to:
  /// **'Not enough free space. About {size} is needed.'**
  String lowStorageWarning(String size);

  /// No description provided for @magicLinkSent.
  ///
  /// In en, this message translates to:
  /// **'Check {email} for your sign-in link.'**
  String magicLinkSent(String email);

  /// No description provided for @massDeletionBody.
  ///
  /// In en, this message translates to:
  /// **'This sync would delete {count} of {total} synced documents. This often means a folder was removed by mistake. Deleted documents go to the recycle bin. Continue?'**
  String massDeletionBody(int count, int total);

  /// No description provided for @movedToRecycleBin.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 document moved to the recycle bin} other{{count} documents moved to the recycle bin}}'**
  String movedToRecycleBin(int count);

  /// No description provided for @nextBackup.
  ///
  /// In en, this message translates to:
  /// **'Next backup: around {date}'**
  String nextBackup(String date);

  /// No description provided for @notConfiguredInBuild.
  ///
  /// In en, this message translates to:
  /// **'Not configured in this build ({what})'**
  String notConfiguredInBuild(String what);

  /// No description provided for @passwordProtectedFound.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 password-protected PDF found. You will be asked for its password.} other{{count} password-protected PDFs found. You will be asked for their passwords.}}'**
  String passwordProtectedFound(int count);

  /// No description provided for @preserveHierarchyBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Recreate 1 folder in your library} other{Recreate {count} folders in your library}}'**
  String preserveHierarchyBody(int count);

  /// No description provided for @previewSelection.
  ///
  /// In en, this message translates to:
  /// **'{selected} of {total} selected'**
  String previewSelection(int selected, int total);

  /// No description provided for @quotaUsed.
  ///
  /// In en, this message translates to:
  /// **'{used} used'**
  String quotaUsed(String used);

  /// No description provided for @quotaUsedOf.
  ///
  /// In en, this message translates to:
  /// **'{used} of {total} used'**
  String quotaUsedOf(String used, String total);

  /// No description provided for @recycleBinCount.
  ///
  /// In en, this message translates to:
  /// **'{count} documents, kept for 30 days'**
  String recycleBinCount(int count);

  /// No description provided for @removeDuplicatesBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 extra copy will move to the recycle bin. The oldest copy of each document is kept.} other{{count} extra copies will move to the recycle bin. The oldest copy of each document is kept.}}'**
  String removeDuplicatesBody(int count);

  /// No description provided for @restoreFrom.
  ///
  /// In en, this message translates to:
  /// **'Restore from {name}'**
  String restoreFrom(String name);

  /// No description provided for @restoreSummary.
  ///
  /// In en, this message translates to:
  /// **'Restored {restored} · duplicates skipped {duplicates} · kept both {keptBoth} · replaced {replaced} · skipped {skipped} · damaged {damaged}'**
  String restoreSummary(
    int restored,
    int duplicates,
    int keptBoth,
    int replaced,
    int skipped,
    int damaged,
  );

  /// No description provided for @scheduleLabel.
  ///
  /// In en, this message translates to:
  /// **'Schedule: {name}'**
  String scheduleLabel(String name);

  /// No description provided for @skippedCount.
  ///
  /// In en, this message translates to:
  /// **'Skipped: {count}'**
  String skippedCount(int count);

  /// No description provided for @skippedFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file will be skipped} other{{count} files will be skipped}}'**
  String skippedFiles(int count);

  /// No description provided for @syncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync failed: {error}'**
  String syncFailed(String error);

  /// No description provided for @syncOnWith.
  ///
  /// In en, this message translates to:
  /// **'Syncing with {name}'**
  String syncOnWith(String name);

  /// No description provided for @syncSummary.
  ///
  /// In en, this message translates to:
  /// **'Uploaded {up} · downloaded {down} · conflicts {conflicts}'**
  String syncSummary(int up, int down, int conflicts);

  /// No description provided for @usedByLoloScan.
  ///
  /// In en, this message translates to:
  /// **'LoloScan uses {size}'**
  String usedByLoloScan(String size);

  /// No description provided for @pendingChanges.
  ///
  /// In en, this message translates to:
  /// **'Waiting to upload: {count}'**
  String pendingChanges(int count);

  /// No description provided for @s3KeyAdvice.
  ///
  /// In en, this message translates to:
  /// **'Use an access key limited to this one bucket. It is stored in the Android Keystore on this device only.'**
  String get s3KeyAdvice;

  /// No description provided for @csShare1Title.
  ///
  /// In en, this message translates to:
  /// **'Open CamScanner and select documents'**
  String get csShare1Title;

  /// No description provided for @csShare1Body.
  ///
  /// In en, this message translates to:
  /// **'Long-press a document, then select every document you want to move.'**
  String get csShare1Body;

  /// No description provided for @csShare2Title.
  ///
  /// In en, this message translates to:
  /// **'Tap Share and choose PDF'**
  String get csShare2Title;

  /// No description provided for @csShare2Body.
  ///
  /// In en, this message translates to:
  /// **'PDF keeps all pages and the text layer. Choose JPG if you prefer separate images.'**
  String get csShare2Body;

  /// No description provided for @csShare3Title.
  ///
  /// In en, this message translates to:
  /// **'Pick LoloScan'**
  String get csShare3Title;

  /// No description provided for @csShare3Body.
  ///
  /// In en, this message translates to:
  /// **'LoloScan opens the import wizard and shows what will be imported before anything is saved.'**
  String get csShare3Body;

  /// No description provided for @csFolder1Title.
  ///
  /// In en, this message translates to:
  /// **'Save documents to your device'**
  String get csFolder1Title;

  /// No description provided for @csFolder1Body.
  ///
  /// In en, this message translates to:
  /// **'In CamScanner, use Share or Export and save the PDFs or images to a folder, for example Documents/CamScanner.'**
  String get csFolder1Body;

  /// No description provided for @csFolder2Title.
  ///
  /// In en, this message translates to:
  /// **'Choose that folder here'**
  String get csFolder2Title;

  /// No description provided for @csFolder2Body.
  ///
  /// In en, this message translates to:
  /// **'Internal storage, SD card and USB drives all work. Android asks you to allow access to that one folder only.'**
  String get csFolder2Body;

  /// No description provided for @csFolder3Title.
  ///
  /// In en, this message translates to:
  /// **'Review and import'**
  String get csFolder3Title;

  /// No description provided for @csFolder3Body.
  ///
  /// In en, this message translates to:
  /// **'Sub-folders become folders in LoloScan, and duplicates are detected by SHA-256 so nothing is imported twice.'**
  String get csFolder3Body;

  /// No description provided for @csCloud1Title.
  ///
  /// In en, this message translates to:
  /// **'Send PDFs to your cloud from CamScanner'**
  String get csCloud1Title;

  /// No description provided for @csCloud1Body.
  ///
  /// In en, this message translates to:
  /// **'Share or upload the documents to Google Drive, OneDrive or Dropbox.'**
  String get csCloud1Body;

  /// No description provided for @csCloud2Title.
  ///
  /// In en, this message translates to:
  /// **'Import from Cloud Storage'**
  String get csCloud2Title;

  /// No description provided for @csCloud2Body.
  ///
  /// In en, this message translates to:
  /// **'Connect the same account in LoloScan, open the folder and choose Import.'**
  String get csCloud2Body;

  /// No description provided for @ocrLanguages.
  ///
  /// In en, this message translates to:
  /// **'OCR languages'**
  String get ocrLanguages;

  /// No description provided for @ocrLanguagesBody.
  ///
  /// In en, this message translates to:
  /// **'Arabic and English work offline out of the box. Other languages are downloaded only when you choose them, checked for integrity, and then work offline too.'**
  String get ocrLanguagesBody;

  /// No description provided for @ocrLanguagesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose and download recognition languages'**
  String get ocrLanguagesSubtitle;

  /// No description provided for @downloadedModels.
  ///
  /// In en, this message translates to:
  /// **'Downloaded models'**
  String get downloadedModels;

  /// No description provided for @modelBundled.
  ///
  /// In en, this message translates to:
  /// **'Included · works offline'**
  String get modelBundled;

  /// No description provided for @modelIntegrityFailed.
  ///
  /// In en, this message translates to:
  /// **'The download was damaged and has been discarded. Try again.'**
  String get modelIntegrityFailed;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @modelInstalled.
  ///
  /// In en, this message translates to:
  /// **'Downloaded · {size}'**
  String modelInstalled(String size);

  /// No description provided for @modelAvailable.
  ///
  /// In en, this message translates to:
  /// **'Download {size}'**
  String modelAvailable(String size);

  /// No description provided for @downloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed: {error}'**
  String downloadFailed(String error);

  /// No description provided for @reviewCaptures.
  ///
  /// In en, this message translates to:
  /// **'Review pages'**
  String get reviewCaptures;

  /// No description provided for @reviewCapturesHint.
  ///
  /// In en, this message translates to:
  /// **'Check the corners before saving. Tap a page to adjust its crop, drag to reorder, or delete the ones you don\'t want.'**
  String get reviewCapturesHint;

  /// No description provided for @discardScanTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard this scan?'**
  String get discardScanTitle;

  /// No description provided for @discardScanBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 unsaved page will be deleted.} other{{count} unsaved pages will be deleted.}}'**
  String discardScanBody(int count);

  /// No description provided for @keepScanning.
  ///
  /// In en, this message translates to:
  /// **'Keep scanning'**
  String get keepScanning;

  /// No description provided for @scanSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'The scan couldn\'t be saved: {error}. Your pages are kept, so you can try again.'**
  String scanSaveFailed(String error);

  /// No description provided for @editPage.
  ///
  /// In en, this message translates to:
  /// **'Edit page'**
  String get editPage;

  /// No description provided for @noCrop.
  ///
  /// In en, this message translates to:
  /// **'No crop'**
  String get noCrop;

  /// No description provided for @noCropFillsFrame.
  ///
  /// In en, this message translates to:
  /// **'The page fills the frame, so it won\'t be cropped.'**
  String get noCropFillsFrame;

  /// No description provided for @noCropNotFound.
  ///
  /// In en, this message translates to:
  /// **'No page edges found, so the whole photo is kept.'**
  String get noCropNotFound;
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
