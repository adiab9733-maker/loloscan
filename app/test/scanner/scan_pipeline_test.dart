import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:loloscan/core/providers.dart';
import 'package:loloscan/core/vision/enhancement.dart';
import 'package:loloscan/core/vision/geometry.dart';
import 'package:loloscan/features/documents/data/document_repository.dart';
import 'package:loloscan/features/documents/data/library_database.dart';
import 'package:loloscan/features/scanner/application/scan_service.dart';
import 'package:path/path.dart' as p;

void main() {
  group('renderPageInIsolate', () {
    final big = img.encodeJpg(img.Image(width: 4000, height: 3000)..clear(img.ColorRgb8(240, 240, 240)));

    test('caps the page at kPageMaxSide and makes the thumbnail from the same render', () {
      final r = renderPageInIsolate(RenderRequest(big, const EditRecipe(filter: ScanFilter.original).toJson()));
      expect(r.width, kPageMaxSide);
      expect(r.height, 2250);
      final thumb = img.decodeJpg(r.thumb)!;
      expect(thumb.width, kThumbMaxSide);
      expect(img.decodeJpg(r.full)!.width, kPageMaxSide);
    });

    test('a crop is dewarped straight into the capped size', () {
      const crop = Quad(Pt(0.05, 0.05), Pt(0.95, 0.05), Pt(0.95, 0.95), Pt(0.05, 0.95));
      final r = renderPageInIsolate(
          RenderRequest(big, const EditRecipe(crop: crop, filter: ScanFilter.original).toJson()));
      expect(r.width <= kPageMaxSide && r.height <= kPageMaxSide, isTrue);
      expect(r.width, kPageMaxSide);
    });

    test('small captures are not upscaled', () {
      final small = img.encodeJpg(img.Image(width: 1200, height: 1600));
      final r = renderPageInIsolate(RenderRequest(small, const EditRecipe(filter: ScanFilter.original).toJson()));
      expect((r.width, r.height), (1200, 1600));
    });
  });

  test('a capture keeps its edited recipe in the saved draft', () {
    const crop = Quad(Pt(0.1, 0.1), Pt(0.9, 0.1), Pt(0.9, 0.9), Pt(0.1, 0.9));
    final c = const Capture(path: '/x.jpg', quad: crop)
        .withRecipe(const EditRecipe(crop: Quad.full, filter: ScanFilter.grayscale, quarterTurns: 1));
    final back = Capture.fromJson(c.toJson());
    expect(back.quad, crop);
    expect(back.recipe!.crop, Quad.full);
    expect(back.recipeFor(ScanFilter.magicColor).filter, ScanFilter.grayscale);
    expect(const Capture(path: '/y.jpg').recipeFor(ScanFilter.magicColor).crop, Quad.full);
  });

  group('cleanOrphans', () {
    late Directory root;
    late LibraryDatabase db;
    late DocumentRepository repo;
    late ScanService svc;
    late AppStorage storage;

    setUp(() {
      root = Directory.systemTemp.createTempSync('lolo_orphans');
      storage = AppStorage(root);
      db = LibraryDatabase.inMemory();
      repo = DocumentRepository(db);
      svc = ScanService(storage, repo);
    });
    tearDown(() {
      db.close();
      root.deleteSync(recursive: true);
    });

    File file(Directory d, String name, {bool old = true}) {
      final f = File(p.join(d.path, name))..writeAsBytesSync([1, 2, 3]);
      if (old) f.setLastModifiedSync(DateTime.now().subtract(const Duration(days: 3)));
      return f;
    }

    test('deletes only old files that nothing refers to', () async {
      final page = file(storage.originals, 'page.jpg');
      final rendered = file(storage.rendered, 'page-r.jpg');
      final versioned = file(storage.originals, 'old-version.jpg');
      final draft = file(storage.originals, 'draft.jpg');
      final orphan = file(storage.originals, 'orphan.jpg');
      final orphanThumb = file(storage.thumbs, 'gone.jpg');
      final fresh = file(storage.originals, 'just-captured.jpg', old: false);

      final d = repo.createDocument(title: 'Doc');
      final pg = repo.addPage(d.id, originalPath: versioned.path);
      repo.snapshot(d.id); // version history now refers to old-version.jpg
      repo.deletePage(pg.id);
      final pg2 = repo.addPage(d.id, originalPath: page.path);
      repo.updatePage(pg2.id, renderedPath: rendered.path);
      repo.saveScanSession('s1', 'document', {
        'captures': [
          {'path': draft.path}
        ]
      });

      final freed = await svc.cleanOrphans();
      expect(freed, 6);
      expect(orphan.existsSync(), isFalse);
      expect(orphanThumb.existsSync(), isFalse);
      for (final kept in [page, rendered, versioned, draft, fresh]) {
        expect(kept.existsSync(), isTrue, reason: kept.path);
      }
    });
  });
}
