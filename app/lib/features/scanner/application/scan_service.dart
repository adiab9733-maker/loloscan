import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show PaintingBinding;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';
import 'package:pointycastle/export.dart' show SHA256Digest;
import 'package:uuid/uuid.dart';

import '../../../core/ocr/ocr_models.dart';
import '../../../core/pdf/page_layout.dart';
import '../../../core/pdf/pdf_builder.dart';
import '../../../core/providers.dart';
import '../../../core/vision/document_detector.dart';
import '../../../core/vision/enhancement.dart';
import '../../../core/vision/geometry.dart';
import '../../../core/vision/image_ops.dart';
import '../../documents/data/document_repository.dart';
import '../../documents/domain/models.dart';
import '../domain/scan_mode.dart';

/// A capture waiting to become a page.
class Capture {
  const Capture({required this.path, this.quad, this.recipe});
  final String path;
  final Quad? quad;
  final EditRecipe? recipe;

  /// The recipe this capture will be saved with: the user's edits if any,
  /// otherwise the detected corners and the mode's filter.
  EditRecipe recipeFor(ScanFilter defaultFilter) => recipe ?? EditRecipe(crop: quad ?? Quad.full, filter: defaultFilter);

  Capture withRecipe(EditRecipe r) => Capture(path: path, quad: quad, recipe: r);

  Map<String, dynamic> toJson() =>
      {'path': path, if (quad != null) 'quad': quad!.toJson(), if (recipe != null) 'recipe': recipe!.toJson()};
  factory Capture.fromJson(Map<String, dynamic> j) => Capture(
        path: j['path'] as String,
        quad: j['quad'] == null ? null : Quad.fromJson(j['quad'] as List),
        recipe: j['recipe'] == null ? null : EditRecipe.fromJson(j['recipe'] as Map<String, dynamic>),
      );
}

/// Why a capture is kept uncropped, so the UI can say so instead of
/// cropping silently.
enum NoCropReason { notFound, fillsFrame }

typedef CropDetection = ({Quad? quad, NoCropReason? noCrop});

FrameAnalysis? _detectInIsolate(Uint8List bytes) {
  final im = img.decodeImage(bytes);
  if (im == null) return null;
  // Shrink first, then rotate the small copy: no full-size rotated copy.
  final ifd = im.exif.imageIfd;
  final orientation = ifd.hasOrientation ? ifd.orientation : null;
  ifd.orientation = null;
  final small = img.copyResize(im, width: im.width >= im.height ? 512 : null,
      height: im.width < im.height ? 512 : null);
  if (orientation != null && orientation != 1) {
    small.exif.imageIfd.orientation = orientation;
  }
  final oriented = orientation != null && orientation != 1 ? img.bakeOrientation(small) : small;
  return const DocumentDetector(workingSize: 512).analyzeLuma(ImageOps.luma(oriented), oriented.width, oriented.height);
}

/// Orchestrates captures -> pages -> exports. Heavy pixel work always runs in
/// a background isolate via [compute] so the UI thread stays at 60/120 fps.
class ScanService {
  ScanService(this._storage, this._repo);
  final AppStorage _storage;
  final DocumentRepository _repo;
  DocumentRepository get repo => _repo;
  static const _uuid = Uuid();

  /// Copies a camera/gallery file into app storage untouched (originals are
  /// never re-encoded, so quality is preserved).
  Future<String> keepOriginal(String sourcePath) async {
    final ext = p.extension(sourcePath).toLowerCase();
    final dest = p.join(_storage.originals.path, '${_uuid.v4()}${ext.isEmpty ? '.jpg' : ext}');
    await File(sourcePath).copy(dest);
    return dest;
  }

  /// Detected page corners, or null with the reason the photo stays whole.
  Future<CropDetection> detectCrop(String path) async {
    final a = await compute(_detectInIsolate, await File(path).readAsBytes());
    if (a?.quad != null) return (quad: a!.quad, noCrop: null);
    return (quad: null, noCrop: a?.coversFrame == true ? NoCropReason.fillsFrame : NoCropReason.notFound);
  }

  Future<Quad?> detect(String path) async => (await detectCrop(path)).quad;

  /// Renders the page (longest side at most [kPageMaxSide]) and its
  /// thumbnail from a single decode of the original; updates the DB.
  Future<DocPage> renderPage(DocPage page) async {
    final bytes = await File(page.originalPath).readAsBytes();
    final r = await compute(renderPageInIsolate, RenderRequest(bytes, page.recipe.toJson(), jpegQuality: 92));
    final renderedPath = p.join(_storage.rendered.path, '${page.id}.jpg');
    final thumbPath = p.join(_storage.thumbs.path, '${page.id}.jpg');
    await File(renderedPath).writeAsBytes(r.full, flush: true);
    await File(thumbPath).writeAsBytes(r.thumb, flush: true);
    _repo.updatePage(page.id, renderedPath: renderedPath, thumbPath: thumbPath, width: r.width, height: r.height);
    // Evict any cached image for these paths so the UI shows the new render.
    PaintingBinding.instance.imageCache.clear();
    return _repo.pages(page.documentId).firstWhere((x) => x.id == page.id);
  }

  Future<Document> createFromCaptures(List<Capture> captures, ScanMode mode, {String? title, String? folderId}) async {
    final doc = _repo.createDocument(
      title: title ?? defaultTitle(mode),
      kind: mode == ScanMode.idCard ? DocumentKind.idcard : DocumentKind.scan,
      scanMode: mode.name,
      folderId: folderId,
    );
    for (final c in captures) {
      await addCapture(doc.id, c, mode);
    }
    await refreshSize(doc.id);
    return _repo.get(doc.id)!;
  }

  Future<DocPage> addCapture(String documentId, Capture c, ScanMode mode, {int? position}) async {
    final recipe = c.recipeFor(mode.defaultFilter);
    final page = _repo.addPage(documentId, originalPath: c.path, recipe: recipe, position: position);
    return renderPage(page);
  }

  Future<void> updateRecipe(DocPage page, EditRecipe recipe) async {
    _repo.updatePage(page.id, recipe: recipe);
    await renderPage(_repo.pages(page.documentId).firstWhere((x) => x.id == page.id));
    await refreshSize(page.documentId);
  }

  Future<void> refreshSize(String documentId) async {
    var total = 0;
    final hash = SHA256Digest();
    for (final pg in _repo.pages(documentId)) {
      final f = File(pg.originalPath);
      if (await f.exists()) {
        total += await f.length();
        final h = SHA256Digest().process(await f.readAsBytes());
        hash.update(h, 0, h.length);
      }
      if (pg.renderedPath != null && await File(pg.renderedPath!).exists()) {
        total += await File(pg.renderedPath!).length();
      }
    }
    final digest = Uint8List(hash.digestSize);
    hash.doFinal(digest, 0);
    _repo.setSize(documentId, total);
    _repo.setContentHash(documentId, base64Url.encode(digest));
  }

  /// Imports a PDF: keeps the file byte-for-byte (so annotations, signatures
  /// and watermarks survive) and renders page images via PDFium for the
  /// editor. An existing text layer becomes the page OCR text, so search
  /// works immediately without re-running OCR.
  Future<Document> importPdf(String sourcePath, {String? password, String? title, String? folderId}) async {
    final kept = p.join(_storage.imports.path, '${_uuid.v4()}.pdf');
    await File(sourcePath).copy(kept);
    final PdfDocument pdf;
    try {
      pdf = await PdfDocument.openFile(kept, passwordProvider: password == null ? null : () => password);
    } catch (_) {
      await File(kept).delete();
      rethrow;
    }
    final doc = _repo.createDocument(
      title: title ?? p.basenameWithoutExtension(sourcePath),
      kind: DocumentKind.pdf,
      sourcePdfPath: kept,
      folderId: folderId,
    );
    try {
      for (var i = 0; i < pdf.pages.length; i++) {
        final page = pdf.pages[i];
        final scale = 1600 / (page.width > page.height ? page.width : page.height);
        final r = await page.render(
            fullWidth: page.width * scale, fullHeight: page.height * scale, backgroundColor: 0xFFFFFFFF);
        if (r == null) continue;
        final rgb = img.Image.fromBytes(
                width: r.width, height: r.height, bytes: r.pixels.buffer, numChannels: 4, order: img.ChannelOrder.bgra)
            .convert(numChannels: 3);
        r.dispose();
        final orig = p.join(_storage.originals.path, '${_uuid.v4()}.png');
        await File(orig).writeAsBytes(img.encodePng(rgb));
        final pg = _repo.addPage(doc.id,
            originalPath: orig, recipe: const EditRecipe(filter: ScanFilter.original));
        await renderPage(pg);
        final text = await _pdfTextLayer(page);
        if (text != null) _repo.saveOcr(pg.id, text);
      }
    } finally {
      await pdf.dispose();
    }
    await refreshSize(doc.id);
    return _repo.get(doc.id)!;
  }

  /// Turns a PDF page's embedded text into OCR lines with real positions
  /// (union of the character boxes of each line), normalized to the page.
  static Future<OcrPageResult?> _pdfTextLayer(PdfPage page) async {
    final raw = await page.loadText();
    if (raw == null || raw.fullText.trim().isEmpty) return null;
    final lines = <OcrLine>[];
    var start = 0;
    final t = raw.fullText;
    for (var i = 0; i <= t.length; i++) {
      if (i < t.length && t[i] != '\n' && t[i] != '\r') continue;
      final text = t.substring(start, i).trim();
      if (text.isNotEmpty && start < raw.charRects.length) {
        var l = double.infinity, r = -double.infinity, top = -double.infinity, b = double.infinity;
        for (var k = start; k < i && k < raw.charRects.length; k++) {
          final c = raw.charRects[k];
          if (c.left < l) l = c.left;
          if (c.right > r) r = c.right;
          if (c.top > top) top = c.top;
          if (c.bottom < b) b = c.bottom;
        }
        if (l.isFinite && r.isFinite) {
          lines.add(OcrLine(
            text: text,
            left: (l / page.width).clamp(0, 1),
            top: (1 - top / page.height).clamp(0, 1),
            width: ((r - l) / page.width).clamp(0, 1),
            height: ((top - b) / page.height).clamp(0, 1),
          ));
        }
      }
      start = i + 1;
    }
    if (lines.isEmpty) return null;
    return OcrPageResult(blocks: [OcrBlock(lines)], engine: 'pdf-text');
  }

  Future<Document> importImages(List<String> paths, {ScanMode mode = ScanMode.document}) async {
    final captures = <Capture>[];
    for (final path in paths) {
      final kept = await keepOriginal(path);
      captures.add(Capture(path: kept, quad: await detect(kept)));
    }
    return createFromCaptures(captures, mode);
  }

  /// Exports the document to a PDF file and returns its path.
  Future<String> exportPdf(String documentId, ExportOptions options) async {
    final doc = _repo.get(documentId)!;
    final pages = <PdfSourcePage>[];
    for (var pg in _repo.pages(documentId)) {
      if (pg.renderedPath == null || !File(pg.renderedPath!).existsSync()) pg = await renderPage(pg);
      final bytes = await File(pg.renderedPath!).readAsBytes();
      pages.add(PdfSourcePage(jpeg: bytes, width: pg.width ?? 1000, height: pg.height ?? 1414, ocr: pg.ocr));
    }
    final font = await rootBundle.load('assets/fonts/NotoSansArabic-Regular.ttf');
    final bytes = doc.kind == DocumentKind.idcard && pages.isNotEmpty
        ? await PdfBuilder().buildIdCardA4(
            front: pages.first.jpeg,
            back: pages.length > 1 ? pages[1].jpeg : null,
            userPassword: options.userPassword,
          )
        : await PdfBuilder(textLayerFont: font).build(pages, options);
    final out = p.join(_storage.exports.path, '${_safeName(doc.title)}.pdf');
    await File(out).writeAsBytes(bytes, flush: true);
    return out;
  }

  Future<int> estimatePdfSize(String documentId) async {
    final pages = <PdfSourcePage>[];
    for (final pg in _repo.pages(documentId)) {
      final f = File(pg.renderedPath ?? pg.originalPath);
      pages.add(PdfSourcePage(jpeg: await f.readAsBytes(), width: pg.width ?? 0, height: pg.height ?? 0, ocr: pg.ocr));
    }
    return PdfBuilder.estimateSize(pages);
  }

  Future<List<String>> exportImages(String documentId) async {
    final doc = _repo.get(documentId)!;
    final out = <String>[];
    var i = 1;
    for (final pg in _repo.pages(documentId)) {
      final src = pg.renderedPath ?? pg.originalPath;
      final dest = p.join(_storage.exports.path, '${_safeName(doc.title)}_${i++}.jpg');
      await File(src).copy(dest);
      out.add(dest);
    }
    return out;
  }

  static String defaultTitle(ScanMode mode) {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${mode.titlePrefix} ${n.year}-${two(n.month)}-${two(n.day)} ${two(n.hour)}.${two(n.minute)}';
  }

  static String _safeName(String s) => s.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();

  /// Deletes files in originals/, rendered/ and thumbs/ that nothing in the
  /// library refers to (left behind by a crash or a discarded scan). Files
  /// younger than [minAge] are skipped so captures and imports in progress
  /// are never touched. Returns the number of bytes freed.
  Future<int> cleanOrphans({Duration minAge = const Duration(hours: 24)}) async {
    // Plain substring match on the file name: anything mentioned anywhere is
    // kept, so a reference in an unexpected format can only keep a file.
    final refs = _repo.fileReferences().join('\n');
    final cutoff = DateTime.now().subtract(minAge);
    var freed = 0;
    for (final dir in [_storage.originals, _storage.rendered, _storage.thumbs]) {
      if (!await dir.exists()) continue;
      await for (final e in dir.list(followLinks: false)) {
        if (e is! File) continue;
        final name = p.basename(e.path);
        if (refs.contains(name)) continue;
        final stat = await e.stat();
        if (stat.modified.isAfter(cutoff)) continue;
        freed += stat.size;
        await e.delete();
      }
    }
    return freed;
  }

  Future<void> deleteFiles(Iterable<String> paths) async {
    for (final path in paths) {
      final f = File(path);
      if (await f.exists()) await f.delete();
    }
  }
}

final scanServiceProvider =
    Provider<ScanService>((ref) => ScanService(ref.watch(appStorageProvider), ref.watch(documentRepositoryProvider)));

/// The last scan that failed to save, shown on the home screen until the user
/// dismisses it. The scan's pages stay in the unsaved session.
class ScanError {
  const ScanError(this.message, this.sessionId, this.mode, {this.appendTo});
  final String message;
  final String? appendTo;
  final String sessionId;
  final String mode;
}

class ScanErrorNotifier extends Notifier<ScanError?> {
  @override
  ScanError? build() => null;
  void report(ScanError e) => state = e;
  void clear() => state = null;
}

final scanErrorProvider = NotifierProvider<ScanErrorNotifier, ScanError?>(ScanErrorNotifier.new);
