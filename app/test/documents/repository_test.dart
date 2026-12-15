import 'package:flutter_test/flutter_test.dart';
import 'package:loloscan/core/ocr/ocr_models.dart';
import 'package:loloscan/features/documents/data/document_repository.dart';
import 'package:loloscan/features/documents/data/library_database.dart';
import 'package:loloscan/features/documents/domain/models.dart';

void main() {
  late LibraryDatabase db;
  late DocumentRepository repo;
  var now = DateTime(2026, 1, 1);

  setUp(() {
    db = LibraryDatabase.inMemory();
    now = DateTime(2026, 1, 1);
    repo = DocumentRepository(db, clock: () => now);
  });
  tearDown(() => db.close());

  OcrPageResult ocr(String text) => OcrPageResult(engine: 'test', blocks: [
        OcrBlock([OcrLine(text: text, left: 0, top: 0, width: 1, height: .1)]),
      ]);

  test('create, page, reorder, delete page', () {
    final d = repo.createDocument(title: 'Contract');
    final a = repo.addPage(d.id, originalPath: '/a.jpg');
    final b = repo.addPage(d.id, originalPath: '/b.jpg');
    final c = repo.addPage(d.id, originalPath: '/c.jpg', position: 0);
    expect(repo.pages(d.id).map((p) => p.id), [c.id, a.id, b.id]);
    repo.reorderPages(d.id, [b.id, c.id, a.id]);
    expect(repo.pages(d.id).map((p) => p.originalPath), ['/b.jpg', '/c.jpg', '/a.jpg']);
    expect(repo.deletePage(c.id), contains('/c.jpg'));
    expect(repo.pages(d.id).map((p) => p.position), [0, 1]);
    expect(repo.get(d.id)!.pageCount, 2);
  });

  test('full-text search finds Arabic without diacritics and English prefixes', () {
    final d1 = repo.createDocument(title: 'عقد إيجار');
    final p1 = repo.addPage(d1.id, originalPath: '/1.jpg');
    repo.saveOcr(p1.id, ocr('يُدفعُ الإيجارُ شهرياً في القاهرة'));
    final d2 = repo.createDocument(title: 'Invoice 2026');
    final p2 = repo.addPage(d2.id, originalPath: '/2.jpg');
    repo.saveOcr(p2.id, ocr('Total amount due: 1,250 EGP'));

    expect(repo.search('القاهرة').map((h) => h.documentId), [d1.id]);
    expect(repo.search('يدفع').map((h) => h.documentId), [d1.id]); // tashkeel ignored
    expect(repo.search('amou').map((h) => h.documentId), [d2.id]);
    expect(repo.search('invoice').map((h) => h.documentId), contains(d2.id));
  });

  test('trash, restore, purge, and trashed docs are hidden from search', () {
    final d = repo.createDocument(title: 'Old receipt');
    repo.trash([d.id]);
    expect(repo.list(), isEmpty);
    expect(repo.list(trash: true).single.id, d.id);
    expect(repo.search('receipt'), isEmpty);
    repo.restore([d.id]);
    expect(repo.list().single.id, d.id);
    repo.trash([d.id]);
    now = now.add(const Duration(days: 31));
    repo.purgeTrash();
    expect(repo.get(d.id), isNull);
  });

  test('folders, tags, favorites, sorting, stats, duplicates', () {
    final f = repo.createFolder('Bills');
    final a = repo.createDocument(title: 'b-doc', folderId: f.id);
    now = now.add(const Duration(minutes: 1));
    final b = repo.createDocument(title: 'a-doc');
    repo.addTag(a.id, 'tax');
    repo.setFavorite(b.id, true);
    expect(repo.list(allFolders: false, folderId: f.id).single.id, a.id);
    expect(repo.list(tag: 'tax').single.id, a.id);
    expect(repo.list(favoritesOnly: true).single.id, b.id);
    expect(repo.list(sort: SortBy.name, descending: false).map((d) => d.title), ['a-doc', 'b-doc']);
    repo.setContentHash(a.id, 'h');
    repo.setContentHash(b.id, 'h');
    expect(repo.duplicateGroups().single, unorderedEquals([a.id, b.id]));
    expect(repo.stats().documents, 2);
  });

  test('interrupted scan session survives and can be cleared', () {
    repo.saveScanSession('s1', 'document', {'captures': ['/x.jpg']});
    expect(repo.pendingScanSession()!['captures'], ['/x.jpg']);
    repo.clearScanSession('s1');
    expect(repo.pendingScanSession(), isNull);
  });
}
