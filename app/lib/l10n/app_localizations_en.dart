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

  @override
  String get accessKey => 'Access key ID';

  @override
  String get accountDeleted => 'Your LoloScan Cloud account was deleted.';

  @override
  String get agree => 'I agree';

  @override
  String get allowMobileData => 'Allow mobile data';

  @override
  String get allowMobileDataBody =>
      'Back up over mobile data when Wi-Fi is not available. Charges from your carrier may apply.';

  @override
  String get alreadyInLibrary => 'Already in your library';

  @override
  String get analyzing => 'Analyzing files…';

  @override
  String get appPassword => 'App password';

  @override
  String get areaDatabase => 'Library database';

  @override
  String get areaExports => 'Exports';

  @override
  String get areaImports => 'Imported originals';

  @override
  String get areaOriginals => 'Original scans';

  @override
  String get areaRendered => 'Edited pages';

  @override
  String get areaSignatures => 'Signatures';

  @override
  String get areaTemp => 'Temporary files';

  @override
  String get areaThumbs => 'Thumbnails';

  @override
  String get autoSync => 'Automatic sync';

  @override
  String get autoSyncBody =>
      'Sync in the background after changes and every few hours.';

  @override
  String get back => 'Back';

  @override
  String get backingUp => 'Backing up…';

  @override
  String get backupDestination => 'Backup destination';

  @override
  String get backupFileShareText => 'LoloScan backup';

  @override
  String get backupHistory => 'Backup history';

  @override
  String get backupNow => 'Back up now';

  @override
  String get backupPassword => 'Backup password';

  @override
  String get backupPasswordWarning =>
      'At least 8 characters. Without this password the backup cannot be opened, and LoloScan cannot recover it for you.';

  @override
  String get backupRestore => 'Backup & Restore';

  @override
  String get backupRestoreSubtitle => 'Automatic and encrypted backups';

  @override
  String get batteryNote =>
      'Android may delay background backups to save battery.';

  @override
  String get browse => 'Browse';

  @override
  String get bucket => 'Bucket';

  @override
  String get camScannerSafety =>
      'LoloScan only reads copies of your files. Your CamScanner documents and account are never changed, and LoloScan never asks for your CamScanner password.';

  @override
  String get cancelMigrationBody =>
      'Documents already imported stay in your library. You can start the remaining files again later.';

  @override
  String get chooseCamScannerFolder => 'Choose the CamScanner export folder';

  @override
  String get chooseExportedFiles => 'Choose exported files';

  @override
  String get chooseFiles => 'Choose files';

  @override
  String get chooseFolder => 'Choose folder';

  @override
  String get chooseRestorePoint => 'Choose a restore point';

  @override
  String get cleanUp => 'Clean up';

  @override
  String get clearTemporaryFiles => 'Clear temporary files';

  @override
  String get clearTemporaryFilesBody =>
      'Import staging, exports and cache. Your documents are not touched.';

  @override
  String get cloudConsentBody =>
      'LoloScan will upload copies of your documents to the cloud account you choose, only for backup and sync that you turn on. Nothing is uploaded to LoloScan servers unless you choose LoloScan Cloud. You can withdraw this at any time in Privacy & Security.';

  @override
  String get cloudConsentShort => 'Required before any document is uploaded';

  @override
  String get cloudConsentTitle => 'Allow uploading documents to my cloud';

  @override
  String get cloudConsentWithdrawBody =>
      'Turning this off stops backup and sync uploads right away. Files already in your cloud are not deleted.';

  @override
  String get cloudNotConfiguredBody =>
      'LoloScan Cloud is not configured in this build. Everything else works without an account, and you can back up to your own Google Drive, OneDrive, Dropbox, Box, WebDAV or S3 storage.';

  @override
  String get cloudOnlyDocuments => 'Cloud-only documents';

  @override
  String get cloudStorage => 'Cloud Storage';

  @override
  String get connectAccount => 'Connect account';

  @override
  String get connectCloudFirst => 'Connect a cloud account first';

  @override
  String get connectedAccounts => 'Connected accounts';

  @override
  String get copyShareLink => 'Copy share link';

  @override
  String get copyingFolder => 'Copying folder…';

  @override
  String get credentialsStorage => 'Where sign-ins are kept';

  @override
  String get credentialsStorageBody =>
      'Cloud tokens and passwords are kept in the Android Keystore on this device, never in backups or on LoloScan servers.';

  @override
  String get dataAndCloud => 'Data & Cloud';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountBody =>
      'This permanently deletes your LoloScan Cloud account and every file stored in it. Documents on this device stay. This cannot be undone.';

  @override
  String get deleteAccountHint => 'Removes your cloud account and its files';

  @override
  String get deleteAccountNeedsApi =>
      'Needs the LoloScan API, which is not configured in this build';

  @override
  String get destination => 'Destination';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get disconnectAll => 'Disconnect all cloud accounts';

  @override
  String get disconnectAllBody =>
      'Sign-in tokens are removed from this device and revoked where the provider allows. Files in your cloud are not deleted.';

  @override
  String get disconnectBody =>
      'LoloScan will forget this account on this device. Files in the cloud are not deleted.';

  @override
  String get documentsLabel => 'Documents';

  @override
  String get downloadAndShare => 'Download and share';

  @override
  String get downloadForOffline => 'Download for offline use';

  @override
  String get downloadedForOffline => 'Available offline';

  @override
  String get duplicateInSelection => 'Duplicate within this selection';

  @override
  String get duplicates => 'Duplicates';

  @override
  String get duplicatesLabel => 'Duplicates';

  @override
  String get email => 'Email';

  @override
  String get emptyFolder => 'This folder is empty';

  @override
  String get emptyRecycleBin => 'Empty recycle bin';

  @override
  String get encryptBackups => 'Encrypt backups';

  @override
  String get encryptBackupsBody =>
      'AES-256 with your own password. Needed to include signatures.';

  @override
  String get encryption => 'Encryption';

  @override
  String get encryptionOff => 'Off';

  @override
  String get encryptionOn => 'On (AES-256)';

  @override
  String get endpoint => 'Endpoint URL';

  @override
  String get enterBackupPassword =>
      'Enter the password used when this backup was made.';

  @override
  String get errorLog => 'Error log';

  @override
  String get exportBackupBody =>
      'Create one .loloscanbackup file with all documents, folders, tags and text. A password encrypts it with AES-256.';

  @override
  String get exportBackupFile => 'Export backup file';

  @override
  String get exportBackupFileBody => 'A single file you can keep anywhere';

  @override
  String get exportThenImport => 'Export from the app, then import here';

  @override
  String get failedFiles => 'Failed files';

  @override
  String get freeUpSpace => 'Free up space';

  @override
  String get fromCloudStorage => 'From cloud storage';

  @override
  String get genericExportSteps =>
      '1. Open the other app and select your documents.\n2. Choose Share or Export as PDF (or images).\n3. Pick LoloScan from the share sheet, or save to a folder and choose it here.\n\nYour files in the other app are not changed.';

  @override
  String get googleDriveRecommended =>
      'Google Drive is recommended on Android. LoloScan only sees the files it creates or that you open with it.';

  @override
  String get groupImages => 'Group images into documents';

  @override
  String get groupImagesBody =>
      'Images in the same folder become pages of one document, in name order.';

  @override
  String get guestModeBody => 'Everything works offline without an account.';

  @override
  String get httpsOnly => 'Only HTTPS servers are accepted.';

  @override
  String get iCloudNote =>
      'iCloud Drive has no Android access. Export from iPhone to Files, then share to LoloScan.';

  @override
  String get ifDocumentExists => 'If a document already exists';

  @override
  String get importFromCamScanner => 'Import from CamScanner';

  @override
  String get importFromCamScannerBody =>
      'PDFs, images, folders and ZIP exports, with names and order kept';

  @override
  String get importFromCamScannerHomeBody =>
      'Bring your documents over in a few steps';

  @override
  String get importFromOtherApps => 'Import from other apps';

  @override
  String get importFromOtherAppsBody =>
      'Adobe Scan, Microsoft Lens, Genius Scan and more';

  @override
  String get importToLibrary => 'Import to library';

  @override
  String get importZip => 'Import ZIP';

  @override
  String get includeSignatures => 'Include signatures';

  @override
  String get includeSignaturesBody => 'Only when backups are encrypted.';

  @override
  String get integrityVerified => 'Integrity verified';

  @override
  String get integrityVerifiedBody =>
      'Every imported file was re-read and matched its SHA-256 checksum.';

  @override
  String get interruptedImport => 'An import was interrupted';

  @override
  String get keepBoth => 'Keep both';

  @override
  String get largestDocuments => 'Largest documents';

  @override
  String get libraryRoot => 'Library (top level)';

  @override
  String get linkCopied => 'Link copied';

  @override
  String get loading => 'Loading…';

  @override
  String get localFirstBody =>
      'Your documents are stored on this device. Nothing is uploaded unless you turn on backup or sync, or you choose an online feature and agree to it.';

  @override
  String get localFirstTitle => 'Your documents stay on your device';

  @override
  String get loloScanCloud => 'LoloScan Cloud';

  @override
  String get magicLinkBody =>
      'We will email you a sign-in link. No password needed.';

  @override
  String get massDeletionConfirm => 'Delete them';

  @override
  String get massDeletionTitle => 'Many deletions';

  @override
  String get methodCloud => 'Method 3: from cloud storage';

  @override
  String get methodExportFolder => 'Method 2: export to a folder';

  @override
  String get methodShare => 'Method 1: share to LoloScan';

  @override
  String get migrating => 'Importing…';

  @override
  String get migrationCenter => 'Migration Center';

  @override
  String get migrationCenterSubtitle => 'Import from CamScanner and other apps';

  @override
  String get migrationHistory => 'Migration history';

  @override
  String get migrationReport => 'Migration report';

  @override
  String get migrationWizard => 'Import wizard';

  @override
  String get moveToRecycleBin => 'Move to recycle bin';

  @override
  String get neverBackedUp => 'Not backed up yet';

  @override
  String get noBackupsFound => 'No backups found in this account';

  @override
  String get noBackupsYet => 'No backups yet';

  @override
  String get noCloudAccounts => 'No accounts connected yet';

  @override
  String get noCloudOnlyDocuments => 'All documents are on this device';

  @override
  String get noFoldersSelected => 'No folders selected';

  @override
  String get noMigrationsYet => 'No imports yet';

  @override
  String get noSyncYet => 'Not synced yet';

  @override
  String get notABackup => 'This is not a valid LoloScan backup.';

  @override
  String get nothingSyncedYet => 'Nothing is synced yet. Run a sync first.';

  @override
  String get openLibrary => 'Open library';

  @override
  String get optimizePdfs => 'Optimize PDFs';

  @override
  String get optimizePdfsBody =>
      'Compress a PDF into a new copy. The original stays.';

  @override
  String get otherAppsNote =>
      'Most scanner apps can share or export PDFs and images. LoloScan imports them with names, order and text kept. Your files in the other app are never changed.';

  @override
  String get otherScannerApp => 'Another scanner app';

  @override
  String get pagesLabel => 'Pages';

  @override
  String get passwordRequiredHint =>
      'Password protected. Retry and enter its password.';

  @override
  String get passwordRules =>
      'Use at least 8 characters, and make both entries match.';

  @override
  String get pause => 'Pause';

  @override
  String get portableBackup => 'Portable backup';

  @override
  String get preserveHierarchy => 'Keep folder structure';

  @override
  String get privacySecurity => 'Privacy & Security';

  @override
  String get privacySecuritySubtitle =>
      'What leaves your device, and your consents';

  @override
  String get quotaUnknown => 'Storage use not reported by this provider';

  @override
  String get recommended => 'Recommended';

  @override
  String get reconnect => 'Reconnect';

  @override
  String get recycleBin => 'Recycle bin';

  @override
  String get refresh => 'Refresh';

  @override
  String get region => 'Region';

  @override
  String get removeDuplicates => 'Remove duplicates';

  @override
  String get replaceConfirm =>
      'The current local copies will be moved to the recycle bin and replaced by the backup versions. Continue?';

  @override
  String get replaceExisting => 'Replace existing';

  @override
  String get replaceExistingBody => 'The current copy moves to the recycle bin';

  @override
  String get restoreFinished => 'Restore finished';

  @override
  String get restoreFromFile => 'Restore from file';

  @override
  String get restoreFromFileBody => 'Open a .loloscanbackup file';

  @override
  String get restorePreferences => 'Restore app preferences';

  @override
  String get restoring => 'Restoring…';

  @override
  String get retryFailed => 'Retry failed files';

  @override
  String get review => 'Review';

  @override
  String get schedule => 'Schedule';

  @override
  String get scheduleAfterScan => 'After each scan';

  @override
  String get scheduleDaily => 'Daily';

  @override
  String get scheduleHourly => 'Hourly';

  @override
  String get scheduleManual => 'Manual only';

  @override
  String get scheduleWeekly => 'Weekly';

  @override
  String get secretKey => 'Secret access key';

  @override
  String get selectAll => 'Select all';

  @override
  String get selectNone => 'Select none';

  @override
  String get selectSourcesHint => 'Choose files, a folder or a ZIP to import.';

  @override
  String get sendLink => 'Send link';

  @override
  String get serverUrl => 'Server URL';

  @override
  String get setPasswordFirst => 'Set a backup password first.';

  @override
  String get shareLinkUnsupported =>
      'This provider does not offer share links here.';

  @override
  String get sharedFiles => 'Shared files';

  @override
  String get signInExpired => 'Sign-in expired. Reconnect the account.';

  @override
  String get signInWithApple => 'Continue with Apple';

  @override
  String get signInWithEmail => 'Continue with email';

  @override
  String get signInWithGoogle => 'Continue with Google';

  @override
  String get signOutBody => 'Documents on this device stay';

  @override
  String get signOutEverywhere => 'Sign out on all devices';

  @override
  String get signedInBody => 'Signed in to LoloScan Cloud';

  @override
  String get sizeLabel => 'Size';

  @override
  String get skipBackupArchive => 'LoloScan backup: use Restore instead';

  @override
  String get skipCorrupt => 'Damaged file';

  @override
  String get skipDuplicates => 'Skip duplicates';

  @override
  String get skipExisting => 'Skip';

  @override
  String get skipUnreadable => 'Could not be read';

  @override
  String get skipUnsafe => 'Unsafe path inside ZIP';

  @override
  String get skipUnsupported => 'Unsupported file type';

  @override
  String get startMigration => 'Start import';

  @override
  String get storageManager => 'Storage Manager';

  @override
  String get storageManagerSubtitle => 'See what uses space and free it safely';

  @override
  String get syncAccount => 'Sync account';

  @override
  String get syncCenter => 'Sync Center';

  @override
  String get syncCenterSubtitle => 'Keep your devices up to date';

  @override
  String get syncChooseAccount => 'Choose an account to sync with';

  @override
  String get syncDeletions => 'Sync deletions';

  @override
  String get syncDeletionsBody =>
      'Off: deleting here never deletes the cloud copy. On: deletions move to the recycle bin on other devices.';

  @override
  String get syncFolders => 'Folders to sync';

  @override
  String get syncHistory => 'Sync history';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncOff => 'Sync is off';

  @override
  String get thisDevice => 'This device';

  @override
  String get typeDeleteToConfirm => 'Type DELETE to confirm';

  @override
  String get uploadDocument => 'Upload a document';

  @override
  String get useForBackup => 'Use for backup';

  @override
  String get useYourAccount => 'Use your own account';

  @override
  String get username => 'Username';

  @override
  String get verifying => 'Verifying…';

  @override
  String get webdavUrl => 'WebDAV URL';

  @override
  String get whatLeavesDevice => 'What leaves your device';

  @override
  String get whatLeavesDeviceBody =>
      'Backup and sync: copies to the cloud account you chose. AI tools and cloud OCR: only the pages you send, after you agree. Never: your CamScanner or cloud passwords, or the app lock PIN.';

  @override
  String get whileCharging => 'Only while charging';

  @override
  String get wholeLibrary => 'Whole library';

  @override
  String get withPassword => 'With password';

  @override
  String get withoutPassword => 'Without password';

  @override
  String get working => 'Working…';

  @override
  String get wrongPassword => 'Wrong password, or the file was changed.';

  @override
  String accountsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts',
      one: '1 account',
    );
    return '$_temp0';
  }

  @override
  String analyzeFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Analyze $count items',
      one: 'Analyze 1 item',
    );
    return '$_temp0';
  }

  @override
  String andMore(int count) {
    return '…and $count more';
  }

  @override
  String backupDone(int files, String size) {
    return 'Backup finished: $files files uploaded ($size)';
  }

  @override
  String backupIncomplete(int count) {
    return 'This restore point is missing $count files. Choose another one.';
  }

  @override
  String deleteAccountFailed(int code) {
    return 'Could not delete the account (error $code). Nothing was deleted on this device.';
  }

  @override
  String documentsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count documents',
      one: '1 document',
    );
    return '$_temp0';
  }

  @override
  String documentsSelected(int selected, int total) {
    return '$selected of $total documents selected';
  }

  @override
  String duplicateGroupsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count groups of identical documents',
      one: '1 group of identical documents',
    );
    return '$_temp0';
  }

  @override
  String duplicatesSkippedCount(int count) {
    return 'Duplicates skipped: $count';
  }

  @override
  String emptyRecycleBinBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count documents will be deleted permanently. This cannot be undone.',
      one: '1 document will be deleted permanently. This cannot be undone.',
    );
    return '$_temp0';
  }

  @override
  String failedCount(int count) {
    return 'Failed: $count';
  }

  @override
  String freeSpace(String size) {
    return 'Free on device: $size';
  }

  @override
  String freeUpSpaceBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count synced documents will keep only their thumbnails on this device. They stay in your cloud and download again from Sync Center.',
      one: '1 synced document will keep only its thumbnail on this device. It stays in your cloud and downloads again when you open it from Sync Center.',
    );
    return '$_temp0';
  }

  @override
  String freeUpSpaceHint(int count) {
    return 'Keep synced documents in the cloud only. Cloud-only now: $count';
  }

  @override
  String freedSpace(String size) {
    return 'Freed $size';
  }

  @override
  String importAllHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Import $count files here',
      one: 'Import 1 file here',
    );
    return '$_temp0';
  }

  @override
  String importProgressCounts(int done, int total) {
    return '$done of $total';
  }

  @override
  String importSummary(int imported, int duplicates, int failed, int skipped) {
    return 'Imported $imported · duplicates $duplicates · failed $failed · skipped $skipped';
  }

  @override
  String importedCount(int count) {
    return 'Imported: $count';
  }

  @override
  String keptLocal(int count) {
    return '$count kept on device (unsynced changes)';
  }

  @override
  String lastBackup(String date) {
    return 'Last backup: $date';
  }

  @override
  String lastSignIn(String date) {
    return 'Last sign-in: $date';
  }

  @override
  String lastSync(String date) {
    return 'Last sync: $date';
  }

  @override
  String lowStorageWarning(String size) {
    return 'Not enough free space. About $size is needed.';
  }

  @override
  String magicLinkSent(String email) {
    return 'Check $email for your sign-in link.';
  }

  @override
  String massDeletionBody(int count, int total) {
    return 'This sync would delete $count of $total synced documents. This often means a folder was removed by mistake. Deleted documents go to the recycle bin. Continue?';
  }

  @override
  String movedToRecycleBin(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count documents moved to the recycle bin',
      one: '1 document moved to the recycle bin',
    );
    return '$_temp0';
  }

  @override
  String nextBackup(String date) {
    return 'Next backup: around $date';
  }

  @override
  String notConfiguredInBuild(String what) {
    return 'Not configured in this build ($what)';
  }

  @override
  String passwordProtectedFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count password-protected PDFs found. You will be asked for their passwords.',
      one:
          '1 password-protected PDF found. You will be asked for its password.',
    );
    return '$_temp0';
  }

  @override
  String preserveHierarchyBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Recreate $count folders in your library',
      one: 'Recreate 1 folder in your library',
    );
    return '$_temp0';
  }

  @override
  String previewSelection(int selected, int total) {
    return '$selected of $total selected';
  }

  @override
  String quotaUsed(String used) {
    return '$used used';
  }

  @override
  String quotaUsedOf(String used, String total) {
    return '$used of $total used';
  }

  @override
  String recycleBinCount(int count) {
    return '$count documents, kept for 30 days';
  }

  @override
  String removeDuplicatesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count extra copies will move to the recycle bin. The oldest copy of each document is kept.',
      one: '1 extra copy will move to the recycle bin. The oldest copy of each document is kept.',
    );
    return '$_temp0';
  }

  @override
  String restoreFrom(String name) {
    return 'Restore from $name';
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
    return 'Restored $restored · duplicates skipped $duplicates · kept both $keptBoth · replaced $replaced · skipped $skipped · damaged $damaged';
  }

  @override
  String scheduleLabel(String name) {
    return 'Schedule: $name';
  }

  @override
  String skippedCount(int count) {
    return 'Skipped: $count';
  }

  @override
  String skippedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files will be skipped',
      one: '1 file will be skipped',
    );
    return '$_temp0';
  }

  @override
  String syncFailed(String error) {
    return 'Sync failed: $error';
  }

  @override
  String syncOnWith(String name) {
    return 'Syncing with $name';
  }

  @override
  String syncSummary(int up, int down, int conflicts) {
    return 'Uploaded $up · downloaded $down · conflicts $conflicts';
  }

  @override
  String usedByLoloScan(String size) {
    return 'LoloScan uses $size';
  }

  @override
  String pendingChanges(int count) {
    return 'Waiting to upload: $count';
  }

  @override
  String get s3KeyAdvice =>
      'Use an access key limited to this one bucket. It is stored in the Android Keystore on this device only.';

  @override
  String get csShare1Title => 'Open CamScanner and select documents';

  @override
  String get csShare1Body =>
      'Long-press a document, then select every document you want to move.';

  @override
  String get csShare2Title => 'Tap Share and choose PDF';

  @override
  String get csShare2Body =>
      'PDF keeps all pages and the text layer. Choose JPG if you prefer separate images.';

  @override
  String get csShare3Title => 'Pick LoloScan';

  @override
  String get csShare3Body =>
      'LoloScan opens the import wizard and shows what will be imported before anything is saved.';

  @override
  String get csFolder1Title => 'Save documents to your device';

  @override
  String get csFolder1Body =>
      'In CamScanner, use Share or Export and save the PDFs or images to a folder, for example Documents/CamScanner.';

  @override
  String get csFolder2Title => 'Choose that folder here';

  @override
  String get csFolder2Body =>
      'Internal storage, SD card and USB drives all work. Android asks you to allow access to that one folder only.';

  @override
  String get csFolder3Title => 'Review and import';

  @override
  String get csFolder3Body =>
      'Sub-folders become folders in LoloScan, and duplicates are detected by SHA-256 so nothing is imported twice.';

  @override
  String get csCloud1Title => 'Send PDFs to your cloud from CamScanner';

  @override
  String get csCloud1Body =>
      'Share or upload the documents to Google Drive, OneDrive or Dropbox.';

  @override
  String get csCloud2Title => 'Import from Cloud Storage';

  @override
  String get csCloud2Body =>
      'Connect the same account in LoloScan, open the folder and choose Import.';

  @override
  String get ocrLanguages => 'OCR languages';

  @override
  String get ocrLanguagesBody =>
      'Arabic and English work offline out of the box. Other languages are downloaded only when you choose them, checked for integrity, and then work offline too.';

  @override
  String get ocrLanguagesSubtitle =>
      'Choose and download recognition languages';

  @override
  String get downloadedModels => 'Downloaded models';

  @override
  String get modelBundled => 'Included · works offline';

  @override
  String get modelIntegrityFailed =>
      'The download was damaged and has been discarded. Try again.';

  @override
  String get download => 'Download';

  @override
  String modelInstalled(String size) {
    return 'Downloaded · $size';
  }

  @override
  String modelAvailable(String size) {
    return 'Download $size';
  }

  @override
  String downloadFailed(String error) {
    return 'Download failed: $error';
  }

  @override
  String get reviewCaptures => 'Review pages';

  @override
  String get reviewCapturesHint =>
      'Check the corners before saving. Tap a page to adjust its crop, drag to reorder, or delete the ones you don\'t want.';

  @override
  String get discardScanTitle => 'Discard this scan?';

  @override
  String discardScanBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unsaved pages will be deleted.',
      one: '1 unsaved page will be deleted.',
    );
    return '$_temp0';
  }

  @override
  String get keepScanning => 'Keep scanning';

  @override
  String scanSaveFailed(String error) {
    return 'The scan couldn\'t be saved: $error. Your pages are kept, so you can try again.';
  }

  @override
  String get editPage => 'Edit page';

  @override
  String get noCrop => 'No crop';

  @override
  String get noCropFillsFrame =>
      'The page fills the frame, so it won\'t be cropped.';

  @override
  String get noCropNotFound =>
      'No page edges found, so the whole photo is kept.';
}
