import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../domain/models.dart';

final recentDocumentsProvider = Provider<List<Document>>((ref) {
  ref.watch(libraryRevisionProvider);
  return ref.watch(documentRepositoryProvider).recent(limit: 12);
});

final favoriteDocumentsProvider = Provider<List<Document>>((ref) {
  ref.watch(libraryRevisionProvider);
  return ref.watch(documentRepositoryProvider).list(favoritesOnly: true, limit: 12);
});

final storageStatsProvider = Provider<StorageStats>((ref) {
  ref.watch(libraryRevisionProvider);
  return ref.watch(documentRepositoryProvider).stats();
});

class LibraryQuery {
  const LibraryQuery({this.folderId, this.inFolder = false, this.trash = false, this.sort = SortBy.updated, this.tag});
  final String? folderId;
  final bool inFolder;
  final bool trash;
  final SortBy sort;
  final String? tag;

  @override
  bool operator ==(Object other) =>
      other is LibraryQuery &&
      other.folderId == folderId &&
      other.inFolder == inFolder &&
      other.trash == trash &&
      other.sort == sort &&
      other.tag == tag;
  @override
  int get hashCode => Object.hash(folderId, inFolder, trash, sort, tag);
}

final documentListProvider = Provider.family<List<Document>, LibraryQuery>((ref, q) {
  ref.watch(libraryRevisionProvider);
  return ref.watch(documentRepositoryProvider).list(
        folderId: q.folderId,
        allFolders: !q.inFolder,
        trash: q.trash,
        sort: q.sort,
        descending: q.sort != SortBy.name,
        tag: q.tag,
        limit: 500,
      );
});

final folderListProvider = Provider.family<List<Folder>, String?>((ref, parent) {
  ref.watch(libraryRevisionProvider);
  return ref.watch(documentRepositoryProvider).folders(parentId: parent);
});

final documentProvider = Provider.family<Document?, String>((ref, id) {
  ref.watch(libraryRevisionProvider);
  return ref.watch(documentRepositoryProvider).get(id);
});

final pagesProvider = Provider.family<List<DocPage>, String>((ref, id) {
  ref.watch(libraryRevisionProvider);
  return ref.watch(documentRepositoryProvider).pages(id);
});
