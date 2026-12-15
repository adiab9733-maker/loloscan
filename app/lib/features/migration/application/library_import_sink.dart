import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';
import 'package:uuid/uuid.dart';

import '../../../core/migration/file_kind.dart';
import '../../../core/migration/hashing.dart';
import '../../../core/platform/files_bridge.dart';
import '../../../core/providers.dart';
import '../../../core/vision/enhancement.dart';
import '../../scanner/application/scan_service.dart';
import '../../scanner/domain/scan_mode.dart';
import '../data/migration_store.dart';
import 'import_runner.dart';

/// Imports into the real library through [ScanService]. Original bytes are
/// copied, never re-encoded: PDFs are kept whole, images are kept as the
/// page originals. HEIC (which the renderer can't decode) is kept as-is in
/// `imports/` and a quality-100 JPEG working copy becomes the page.
class LibraryImportSink implements ImportSink {
  LibraryImportSink(this._storage, this._scan);

  final AppStorage _storage;
  final ScanService _scan;

  /// Remembers which kept file belongs to which migration item for [verify].
  final Map<String, String> _kept = {};
  static const _uuid = Uuid();

  @override
  Future<String> importPdf(MigrationItem item, {required String title, String? folderId}) async {
    try {
      final doc = await _scan.importPdf(item.path, title: title, folderId: folderId);
      final kept = _scan.repo.sourcePdfPath(doc.id);
      if (kept != null) _kept[item.id] = kept;
      return doc.id;
    } on PdfPasswordException {
      throw const PdfPasswordRequired();
    }
  }

  @override
  Future<String> importImages(List<MigrationItem> items, {required String title, String? folderId}) async {
    final captures = <Capture>[];
    for (final it in items) {
      for (final path in await _keep(it)) {
        captures.add(Capture(path: path, recipe: const EditRecipe(filter: ScanFilter.original)));
      }
    }
    final doc = await _scan.createFromCaptures(captures, ScanMode.document, title: title, folderId: folderId);
    return doc.id;
  }

  /// Returns the page originals created for one source image.
  Future<List<String>> _keep(MigrationItem it) async {
    switch (it.kind) {
      case FileKind.heic:
        final preserved = p.join(_storage.imports.path, '${_uuid.v4()}.heic');
        await File(it.path).copy(preserved);
        _kept[it.id] = preserved;
        final jpeg = p.join(_storage.originals.path, '${_uuid.v4()}.jpg');
        if (!await FilesBridge.instance.heicToJpeg(preserved, jpeg)) {
          throw UnsupportedError('HEIC needs Android 9 or later');
        }
        return [jpeg];
      case FileKind.tiff:
        final preserved = await _scan.keepOriginal(it.path);
        _kept[it.id] = preserved;
        // Multi-page TIFF: one page per frame, decoded off the UI thread.
        final frames = await compute(_tiffFrames, preserved);
        if (frames.length <= 1) return [preserved];
        final out = <String>[];
        for (final f in frames) {
          final path = p.join(_storage.originals.path, '${_uuid.v4()}.png');
          await File(path).writeAsBytes(f, flush: true);
          out.add(path);
        }
        return out;
      default:
        final kept = await _scan.keepOriginal(it.path);
        _kept[it.id] = kept;
        return [kept];
    }
  }

  @override
  Future<bool> verify(String documentId, List<MigrationItem> items) async {
    for (final it in items) {
      final kept = _kept[it.id];
      if (kept == null || it.sha256 == null) return false;
      if (await sha256OfFile(kept) != it.sha256) return false;
    }
    return true;
  }
}

List<Uint8List> _tiffFrames(String path) {
  final decoded = img.decodeTiff(File(path).readAsBytesSync());
  if (decoded == null || decoded.numFrames <= 1) return const [];
  return [for (final f in decoded.frames) img.encodePng(f)];
}
