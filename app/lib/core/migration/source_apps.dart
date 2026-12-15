import 'package:path/path.dart' as p;

/// Scanner apps LoloScan can take documents from. None of them is read
/// directly: their private storage is sandboxed by Android, and LoloScan
/// never asks for another app's account password. Every route below uses
/// files the user exports or shares themselves.
enum SourceApp {
  camScanner('CamScanner', ['camscanner']),
  adobeScan('Adobe Scan', ['adobe scan', 'adobescan']),
  microsoftLens('Microsoft Lens', ['office lens', 'microsoft lens', 'officelens']),
  geniusScan('Genius Scan', ['genius scan', 'geniusscan']),
  swiftScan('SwiftScan', ['swiftscan', 'swift scan']),
  tinyScanner('Tiny Scanner', ['tiny scanner', 'tinyscanner']),
  vFlat('vFlat Scan', ['vflat']),
  scannerPro('Scanner Pro', ['scanner pro', 'scannerpro']),
  googleDriveScanner('Google Drive scanner', ['scanned_', 'drive scan']),
  other('Other app', []);

  const SourceApp(this.label, this.hints);
  final String label;

  /// Lower-case fragments of folder or file names these apps use when
  /// exporting; used to label detected files, never to read app data.
  final List<String> hints;

  /// Typical public folders the user can grant through the system folder
  /// picker. Android 11+ scoped storage forbids listing them without that grant.
  static const publicExportFolders = [
    'Documents/CamScanner',
    'Download/CamScanner',
    'Documents',
    'Download',
    'Pictures',
    'DCIM',
  ];

  static SourceApp? detect(String relPath) {
    final lower = relPath.toLowerCase();
    final name = p.basename(lower);
    for (final app in SourceApp.values) {
      if (app == SourceApp.other) continue;
      for (final h in app.hints) {
        if (lower.split('/').any((seg) => seg.contains(h)) || name.contains(h)) return app;
      }
    }
    // CamScanner's default export names: "CamScanner 03-14-2024 10.21" or
    // "CS 2024-03-14 10.21.33".
    if (RegExp(r'^(camscanner|cs) \d{2,4}[-.]\d{2}[-.]\d{2,4}').hasMatch(name)) return SourceApp.camScanner;
    return null;
  }
}
