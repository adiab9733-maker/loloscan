import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../ocr/ocr_models.dart';
import 'page_layout.dart';
import 'pdf_aes256_encryption.dart';

/// One page image ready for export, plus optional OCR for a text layer.
class PdfSourcePage {
  const PdfSourcePage({required this.jpeg, required this.width, required this.height, this.ocr});
  final Uint8List jpeg;
  final int width;
  final int height;
  final OcrPageResult? ocr;
}

/// Builds PDFs from scanned pages entirely offline.
class PdfBuilder {
  PdfBuilder({this.textLayerFont});

  /// TTF bytes covering Arabic + Latin (e.g. Noto Sans Arabic UI). Needed for
  /// a searchable layer containing non-Latin-1 text; without it such lines
  /// are skipped rather than written with missing glyphs.
  final ByteData? textLayerFont;

  Future<Uint8List> build(List<PdfSourcePage> pages, ExportOptions o) async {
    final doc = pw.Document(
      title: o.title,
      author: o.author,
      subject: o.subject,
      keywords: o.keywords,
      creator: 'LoloScan',
      producer: 'LoloScan PDF engine',
      compress: true,
    );
    final PdfFont layerFont =
        textLayerFont != null ? PdfTtfFont(doc.document, textLayerFont!) : PdfFont.helvetica(doc.document);
    final latinOnly = textLayerFont == null;

    final (cols, rows) = o.grid;
    final perPage = cols * rows;
    for (var start = 0; start < pages.length; start += perPage) {
      final chunk = pages.sublist(start, math.min(start + perPage, pages.length));
      final first = chunk.first;
      final format = o.formatFor(first.width.toDouble(), first.height.toDouble());
      doc.addPage(pw.Page(
        pageFormat: format,
        build: (ctx) {
          pw.Widget cell(PdfSourcePage p) => _imageWithTextLayer(p, o, layerFont, latinOnly);
          if (perPage == 1) return cell(chunk.first);
          return pw.GridView(
            crossAxisCount: cols,
            childAspectRatio: (format.availableWidth / cols) / (format.availableHeight / rows),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            children: [for (final p in chunk) cell(p)],
          );
        },
      ));
    }

    if (o.userPassword != null && o.userPassword!.isNotEmpty) {
      doc.document.encryption = PdfAes256Encryption(
        doc.document,
        userPassword: o.userPassword!,
        ownerPassword: o.ownerPassword,
        permissions: PdfPermissions(print: o.allowPrint, printHighQuality: o.allowPrint, copy: o.allowCopy),
      );
    }
    return doc.save();
  }

  pw.Widget _imageWithTextLayer(PdfSourcePage p, ExportOptions o, PdfFont font, bool latinOnly) {
    var bytes = p.jpeg;
    if (o.grayscale) {
      final decoded = img.decodeJpg(bytes);
      if (decoded != null) bytes = img.encodeJpg(img.grayscale(decoded), quality: o.jpegQuality);
    }
    final image = pw.MemoryImage(bytes);
    final fit = switch (o.fit) {
      ImageFit.fitPage => pw.BoxFit.contain,
      ImageFit.fillPage => pw.BoxFit.cover,
      ImageFit.originalSize => pw.BoxFit.none,
    };
    final aspect = p.width / p.height;
    final lines = o.searchable ? p.ocr?.lines.toList() ?? const <OcrLine>[] : const <OcrLine>[];
    return pw.Center(
      child: pw.AspectRatio(
        aspectRatio: aspect,
        child: pw.CustomPaint(
          foregroundPainter: (canvas, size) {
            for (final l in lines) {
              if (latinOnly && l.text.runes.any((r) => r > 0xFF)) continue;
              _drawInvisibleLine(canvas, size, font, l);
            }
          },
          child: pw.Image(image, fit: fit),
        ),
      ),
    );
  }

  /// Writes [l] with render mode 3 (invisible) so the page stays a pixel
  /// perfect scan while text becomes selectable and searchable.
  static void _drawInvisibleLine(PdfGraphics canvas, PdfPoint size, PdfFont font, OcrLine l) {
    final text = l.text.trim();
    if (text.isEmpty) return;
    final boxW = l.width * size.x;
    final boxH = l.height * size.y;
    final fontSize = math.max(1.0, boxH * 0.85);
    final natural = font.stringMetrics(text).width * fontSize;
    final hScale = natural > 0 ? (boxW / natural * 100) : 100.0;
    final x = l.left * size.x;
    // PDF y grows upward; OCR boxes grow downward.
    final baseline = size.y - (l.top + l.height) * size.y + boxH * 0.15;
    canvas
      ..saveContext()
      ..drawString(font, fontSize, text, x, baseline, scale: hScale, mode: PdfTextRenderingMode.invisible)
      ..restoreContext();
  }

  /// Front and back of an ID-1 card at true physical size on one A4 page,
  /// so a printout matches a photocopy of the real card.
  Future<Uint8List> buildIdCardA4({
    required Uint8List front,
    Uint8List? back,
    String? watermark,
    String? userPassword,
  }) async {
    final doc = pw.Document(creator: 'LoloScan', title: 'ID card copy');
    pw.Widget card(Uint8List b) => pw.Container(
          width: idCardWidthMm * PdfPageFormat.mm,
          height: idCardHeightMm * PdfPageFormat.mm,
          child: pw.Image(pw.MemoryImage(b), fit: pw.BoxFit.fill),
        );
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (_) => pw.Stack(
        alignment: pw.Alignment.center,
        children: [
          pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              card(front),
              if (back != null) pw.SizedBox(height: 20 * PdfPageFormat.mm),
              if (back != null) card(back),
            ],
          ),
          if (watermark != null && watermark.isNotEmpty)
            pw.Transform.rotate(
              angle: -math.pi / 6,
              child: pw.Opacity(
                opacity: 0.25,
                child: pw.Text(watermark, style: pw.TextStyle(fontSize: 28, color: PdfColors.red800)),
              ),
            ),
        ],
      ),
    ));
    if (userPassword != null && userPassword.isNotEmpty) {
      doc.document.encryption = PdfAes256Encryption(doc.document, userPassword: userPassword);
    }
    return doc.save();
  }

  /// Rough output size before export: JPEG payloads plus per-page overhead.
  static int estimateSize(List<PdfSourcePage> pages) =>
      pages.fold<int>(1200, (s, p) => s + p.jpeg.length + 600 + (p.ocr?.text.length ?? 0) * 2);
}
