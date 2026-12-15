import 'package:pdf/pdf.dart';

/// Paper sizes offered on export.
enum PaperSize {
  auto('Auto (fit image)', null),
  a3('A3', PdfPageFormat.a3),
  a4('A4', PdfPageFormat.a4),
  a5('A5', PdfPageFormat.a5),
  a6('A6', PdfPageFormat(105 * PdfPageFormat.mm, 148 * PdfPageFormat.mm)),
  letter('Letter', PdfPageFormat.letter),
  legal('Legal', PdfPageFormat.legal),
  businessCard('Business card', PdfPageFormat(85 * PdfPageFormat.mm, 55 * PdfPageFormat.mm)),
  custom('Custom', null);

  const PaperSize(this.label, this.format);
  final String label;
  final PdfPageFormat? format;
}

enum ImageFit { fitPage, fillPage, originalSize }

/// ID-1 card size (ISO/IEC 7810): national IDs, driving licences, bank cards.
const idCardWidthMm = 85.6;
const idCardHeightMm = 53.98;

class ExportOptions {
  const ExportOptions({
    this.paper = PaperSize.a4,
    this.landscape = false,
    this.customWidthMm = 210,
    this.customHeightMm = 297,
    this.marginMm = 0,
    this.fit = ImageFit.fitPage,
    this.imagesPerPage = 1,
    this.jpegQuality = 90,
    this.grayscale = false,
    this.title,
    this.author,
    this.subject,
    this.keywords,
    this.userPassword,
    this.ownerPassword,
    this.allowPrint = true,
    this.allowCopy = false,
    this.searchable = true,
  });

  final PaperSize paper;
  final bool landscape;
  final double customWidthMm;
  final double customHeightMm;
  final double marginMm;
  final ImageFit fit;

  /// 1, 2, 4, 6 or 8 images tiled per page.
  final int imagesPerPage;
  final int jpegQuality;
  final bool grayscale;
  final String? title;
  final String? author;
  final String? subject;
  final String? keywords;
  final String? userPassword;
  final String? ownerPassword;
  final bool allowPrint;
  final bool allowCopy;

  /// Adds an invisible OCR text layer when OCR results are available.
  final bool searchable;

  PdfPageFormat formatFor(double imageWidthPx, double imageHeightPx) {
    PdfPageFormat f;
    switch (paper) {
      case PaperSize.auto:
        // 200 dpi assumption for camera captures keeps physical size sane.
        f = PdfPageFormat(imageWidthPx * 72 / 200, imageHeightPx * 72 / 200);
        return f.copyWith(marginLeft: 0, marginRight: 0, marginTop: 0, marginBottom: 0);
      case PaperSize.custom:
        f = PdfPageFormat(customWidthMm * PdfPageFormat.mm, customHeightMm * PdfPageFormat.mm);
      default:
        f = paper.format!;
    }
    f = landscape ? f.landscape : f.portrait;
    return f.applyMargin(
      left: marginMm * PdfPageFormat.mm,
      top: marginMm * PdfPageFormat.mm,
      right: marginMm * PdfPageFormat.mm,
      bottom: marginMm * PdfPageFormat.mm,
    );
  }

  /// Grid (columns, rows) for [imagesPerPage].
  (int, int) get grid => switch (imagesPerPage) {
        2 => (1, 2),
        4 => (2, 2),
        6 => (2, 3),
        8 => (2, 4),
        _ => (1, 1),
      };
}
