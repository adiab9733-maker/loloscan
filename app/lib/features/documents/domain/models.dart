import 'dart:convert';

import '../../../core/ocr/ocr_models.dart';
import '../../../core/vision/enhancement.dart';

enum DocumentKind { scan, pdf, image, idcard }

enum SortBy { updated, created, name, size }

enum SyncState { local, pending, synced, conflict }

class Folder {
  const Folder({
    required this.id,
    required this.name,
    this.parentId,
    this.color,
    this.locked = false,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String? parentId;
  final int? color;
  final bool locked;
  final DateTime createdAt;
}

class DocPage {
  const DocPage({
    required this.id,
    required this.documentId,
    required this.position,
    required this.originalPath,
    required this.recipe,
    this.renderedPath,
    this.thumbPath,
    this.width,
    this.height,
    this.ocr,
  });

  final String id;
  final String documentId;
  final int position;
  final String originalPath;
  final String? renderedPath;
  final String? thumbPath;
  final EditRecipe recipe;
  final int? width;
  final int? height;
  final OcrPageResult? ocr;

  static DocPage fromRow(Map<String, Object?> r) => DocPage(
        id: r['id']! as String,
        documentId: r['document_id']! as String,
        position: r['position']! as int,
        originalPath: r['original_path']! as String,
        renderedPath: r['rendered_path'] as String?,
        thumbPath: r['thumb_path'] as String?,
        recipe: EditRecipe.fromJson(jsonDecode(r['recipe_json']! as String) as Map<String, dynamic>),
        width: r['width'] as int?,
        height: r['height'] as int?,
        ocr: r['ocr_json'] == null
            ? null
            : OcrPageResult.fromJson(jsonDecode(r['ocr_json']! as String) as Map<String, dynamic>),
      );
}

class Document {
  const Document({
    required this.id,
    required this.title,
    required this.kind,
    required this.createdAt,
    required this.updatedAt,
    this.folderId,
    this.scanMode,
    this.favorite = false,
    this.archived = false,
    this.sizeBytes = 0,
    this.pageCount = 0,
    this.coverThumb,
    this.tags = const [],
    this.deletedAt,
    this.syncState = SyncState.local,
    this.version = 1,
  });

  final String id;
  final String title;
  final DocumentKind kind;
  final String? folderId;
  final String? scanMode;
  final bool favorite;
  final bool archived;
  final int sizeBytes;
  final int pageCount;
  final String? coverThumb;
  final List<String> tags;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncState syncState;
  final int version;

  bool get inTrash => deletedAt != null;

  static Document fromRow(Map<String, Object?> r, {List<String> tags = const []}) => Document(
        id: r['id']! as String,
        title: r['title']! as String,
        kind: DocumentKind.values.asNameMap()[r['kind']] ?? DocumentKind.scan,
        folderId: r['folder_id'] as String?,
        scanMode: r['scan_mode'] as String?,
        favorite: (r['favorite'] as int? ?? 0) == 1,
        archived: (r['archived'] as int? ?? 0) == 1,
        sizeBytes: r['size_bytes'] as int? ?? 0,
        pageCount: r['page_count'] as int? ?? 0,
        coverThumb: r['cover_thumb'] as String?,
        tags: tags,
        createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at']! as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(r['updated_at']! as int),
        deletedAt: r['deleted_at'] == null ? null : DateTime.fromMillisecondsSinceEpoch(r['deleted_at']! as int),
        syncState: SyncState.values.asNameMap()[r['sync_state']] ?? SyncState.local,
        version: r['version'] as int? ?? 1,
      );
}

class SearchHit {
  const SearchHit({required this.documentId, required this.title, required this.snippet, this.pageId});
  final String documentId;
  final String? pageId;
  final String title;
  final String snippet;
}

class StorageStats {
  const StorageStats({required this.documents, required this.pages, required this.bytes, required this.inTrash});
  final int documents;
  final int pages;
  final int bytes;
  final int inTrash;
}
