import 'package:material_ui/material_ui.dart';

import '../../../core/vision/enhancement.dart';

/// Specialised scanning modes. Each one picks detection, filter and export
/// defaults; the camera UI reads these instead of branching on mode.
enum ScanMode {
  document(Icons.description_outlined, ScanFilter.autoEnhance, 'Scan', multiPage: true),
  book(Icons.menu_book_outlined, ScanFilter.professionalDocument, 'Book', multiPage: true, splitSpread: true),
  idCard(Icons.badge_outlined, ScanFilter.magicColor, 'ID', twoSided: true, aspect: 85.6 / 53.98),
  passport(Icons.travel_explore_outlined, ScanFilter.magicColor, 'Passport', aspect: 125 / 88),
  receipt(Icons.receipt_long_outlined, ScanFilter.receipt, 'Receipt', multiPage: true),
  whiteboard(Icons.co_present_outlined, ScanFilter.whiteboard, 'Whiteboard', multiPage: true),
  businessCard(Icons.contact_mail_outlined, ScanFilter.magicColor, 'Card', aspect: 85 / 55),
  photo(Icons.photo_outlined, ScanFilter.photo, 'Photo'),
  qr(Icons.qr_code_scanner, ScanFilter.original, 'QR');

  const ScanMode(this.icon, this.defaultFilter, this.titlePrefix,
      {this.multiPage = false, this.twoSided = false, this.splitSpread = false, this.aspect});

  final IconData icon;
  final ScanFilter defaultFilter;
  final String titlePrefix;
  final bool multiPage;

  /// Asks for front then back (ID cards) and lays them out on one A4 page.
  final bool twoSided;

  /// Open-book mode: one capture yields left and right pages.
  final bool splitSpread;

  /// Expected width/height of the physical object, used for the guide frame.
  final double? aspect;
}
