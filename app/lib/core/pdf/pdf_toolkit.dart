import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdfrx/pdfrx.dart';

import 'pdf_builder.dart';
import 'page_layout.dart';

/// Thrown when a PDF needs a password the user has not supplied.
class PdfPasswordRequired implements Exception {
  const PdfPasswordRequired();
}

/// Compression presets. "Lossless" restructures only; others rasterise pages,
/// which is right for scans and is flagged in the UI for text PDFs because
/// it turns vector text into images (OCR can restore a text layer).
enum CompressionLevel {
  lossless(null, null),
  light(200, 85),
  balanced(150, 72),
  strong(110, 55);

  const CompressionLevel(this.dpi, this.jpegQuality);
  final int? dpi;
  final int? jpegQuality;
}

/// Page-level PDF operations backed by PDFium (via pdfrx). Fully offline.
class PdfToolkit {
  const PdfToolkit();

  Future<PdfDocument> open(Uint8List data, {String? password}) async {
    try {
      return await PdfDocument.openData(
        data,
        passwordProvider: password == null ? null : () => password,
        firstAttemptByEmptyPassword: password == null,
      );
    } on PdfPasswordException {
      throw const PdfPasswordRequired();
    }
  }

  Future<int> pageCount(Uint8List data, {String? password}) async {
    final d = await open(data, password: password);
    try {
      return d.pages.length;
    } finally {
      await d.dispose();
    }
  }

  /// Merges documents in order.
  Future<Uint8List> merge(List<Uint8List> files) async {
    final docs = <PdfDocument>[];
    try {
      for (final f in files) {
        docs.add(await open(f));
      }
      final out = await PdfDocument.createNew(sourceName: 'merged.pdf');
      out.pages = [for (final d in docs) ...d.pages];
      final bytes = await out.encodePdf();
      await out.dispose();
      return bytes;
    } finally {
      for (final d in docs) {
        await d.dispose();
      }
    }
  }

  /// Builds a new document from [pageIndexes] (0-based, any order, repeats
  /// allowed) with optional per-page quarter-turn rotation. Covers extract,
  /// delete (pass the complement), duplicate, reorder and rotate.
  Future<Uint8List> rearrange(Uint8List file, List<int> pageIndexes, {Map<int, int> rotate = const {}}) async {
    final d = await open(file);
    try {
      d.pages = [
        for (var i = 0; i < pageIndexes.length; i++)
          _rotated(d.pages[pageIndexes[i]], rotate[i] ?? 0),
      ];
      return await d.encodePdf();
    } finally {
      await d.dispose();
    }
  }

  PdfPage _rotated(PdfPage p, int quarterTurns) {
    final q = quarterTurns % 4;
    return q == 0 ? p : p.rotatedBy(PdfPageRotation.values[q]);
  }

  /// Splits into ranges, e.g. `[(0, 2), (3, 9)]` (inclusive, 0-based).
  Future<List<Uint8List>> split(Uint8List file, List<(int, int)> ranges) async {
    final out = <Uint8List>[];
    for (final (a, b) in ranges) {
      out.add(await rearrange(file, [for (var i = a; i <= b; i++) i]));
    }
    return out;
  }

  Future<Uint8List> deletePages(Uint8List file, Set<int> toDelete) async {
    final n = await pageCount(file);
    return rearrange(file, [for (var i = 0; i < n; i++) if (!toDelete.contains(i)) i]);
  }

  /// Removes the password of a PDF the user can already open. Requires the
  /// correct password; there is no cracking or bypass path.
  Future<Uint8List> unlock(Uint8List file, String password) async {
    final d = await open(file, password: password);
    try {
      return await d.encodePdf(removeSecurity: true);
    } finally {
      await d.dispose();
    }
  }

  /// Renders one page to an RGB image at [dpi].
  Future<img.Image> renderPage(PdfDocument d, int index, {int dpi = 150}) async {
    final page = d.pages[index];
    final w = (page.width * dpi / 72).round();
    final h = (page.height * dpi / 72).round();
    final r = await page.render(fullWidth: w.toDouble(), fullHeight: h.toDouble(), backgroundColor: 0xFFFFFFFF);
    if (r == null) throw StateError('Render failed for page $index');
    try {
      return img.Image.fromBytes(
        width: r.width,
        height: r.height,
        bytes: r.pixels.buffer,
        numChannels: 4,
        order: img.ChannelOrder.bgra,
      ).convert(numChannels: 3);
    } finally {
      r.dispose();
    }
  }

  /// PDF -> JPG/PNG, one image per page.
  Future<List<Uint8List>> toImages(Uint8List file, {int dpi = 150, bool png = false, int jpegQuality = 90}) async {
    final d = await open(file);
    try {
      return [
        for (var i = 0; i < d.pages.length; i++)
          await renderPage(d, i, dpi: dpi).then(
              (im) => png ? img.encodePng(im) : img.encodeJpg(im, quality: jpegQuality)),
      ];
    } finally {
      await d.dispose();
    }
  }

  Future<Uint8List> compress(Uint8List file, CompressionLevel level) async {
    if (level.dpi == null) {
      final d = await open(file);
      try {
        return await d.encodePdf();
      } finally {
        await d.dispose();
      }
    }
    final d = await open(file);
    try {
      final pages = <PdfSourcePage>[];
      for (var i = 0; i < d.pages.length; i++) {
        final im = await renderPage(d, i, dpi: level.dpi!);
        pages.add(PdfSourcePage(
            jpeg: img.encodeJpg(im, quality: level.jpegQuality!), width: im.width, height: im.height));
      }
      return await PdfBuilder().build(
        pages,
        const ExportOptions(paper: PaperSize.auto, searchable: false),
      );
    } finally {
      await d.dispose();
    }
  }

  /// Size estimate for [compress] by encoding the first page and
  /// extrapolating; shown to the user before they commit.
  Future<int> estimateCompressedSize(Uint8List file, CompressionLevel level) async {
    if (level.dpi == null) return file.length;
    final d = await open(file);
    try {
      final im = await renderPage(d, 0, dpi: level.dpi!);
      final one = img.encodeJpg(im, quality: level.jpegQuality!).length + 600;
      return one * d.pages.length + 1200;
    } finally {
      await d.dispose();
    }
  }
}
