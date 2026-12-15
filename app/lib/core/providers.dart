import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../features/documents/data/document_repository.dart';
import '../features/documents/data/library_database.dart';

/// Root directories for app data. Originals are kept separate from derived
/// files so caches can be cleared without ever touching a capture.
class AppStorage {
  AppStorage(this.root);
  final Directory root;

  Directory get originals => _dir('originals');
  Directory get rendered => _dir('rendered');
  Directory get thumbs => _dir('thumbs');
  Directory get imports => _dir('imports');
  Directory get exports => _dir('exports');
  Directory get signatures => _dir('signatures');
  String get databasePath => p.join(root.path, 'library.sqlite');

  Directory _dir(String name) => Directory(p.join(root.path, name))..createSync(recursive: true);

  /// Bytes used by originals + derived files.
  Future<int> usedBytes() async {
    var total = 0;
    await for (final e in root.list(recursive: true, followLinks: false)) {
      if (e is File) total += await e.length();
    }
    return total;
  }
}

final appStorageProvider = Provider<AppStorage>((ref) => throw UnimplementedError('overridden in main'));

final libraryDatabaseProvider = Provider<LibraryDatabase>((ref) {
  final db = LibraryDatabase.open(ref.watch(appStorageProvider).databasePath);
  ref.onDispose(db.close);
  return db;
});

final documentRepositoryProvider =
    Provider<DocumentRepository>((ref) => DocumentRepository(ref.watch(libraryDatabaseProvider)));

/// Bumped after every library mutation so list screens re-query.
final libraryRevisionProvider = NotifierProvider<LibraryRevision, int>(LibraryRevision.new);

class LibraryRevision extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}
