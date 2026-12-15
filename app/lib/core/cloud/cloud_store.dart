import 'dart:io';
import 'dart:typed_data';

/// Storage services LoloScan can use with the user's own account.
enum CloudProvider {
  googleDrive('Google Drive', oauth: true),
  oneDrive('Microsoft OneDrive', oauth: true),
  dropbox('Dropbox', oauth: true),
  box('Box', oauth: true),
  supabase('LoloScan Cloud', oauth: false),
  nextcloud('Nextcloud', oauth: false),
  webdav('WebDAV', oauth: false),
  s3('S3-compatible', oauth: false);

  const CloudProvider(this.label, {required this.oauth});
  final String label;
  final bool oauth;
}

class CloudEntry {
  const CloudEntry({required this.path, required this.isFolder, this.size, this.modified, this.id, this.etag});
  final String path;
  final bool isFolder;
  final int? size;
  final DateTime? modified;
  final String? id;
  final String? etag;

  String get name => path.split('/').where((s) => s.isNotEmpty).lastOrNull ?? '';
}

class CloudQuota {
  const CloudQuota({this.used, this.total});
  final int? used;
  final int? total;
  int? get free => (used == null || total == null) ? null : total! - used!;
}

/// The access token is no longer valid and could not be refreshed; the UI
/// asks the user to sign in again (expired-authentication recovery).
class CloudAuthExpired implements Exception {
  const CloudAuthExpired([this.detail]);
  final String? detail;
  @override
  String toString() => 'CloudAuthExpired: $detail';
}

class CloudQuotaExceeded implements Exception {
  const CloudQuotaExceeded();
}

class CloudNotFound implements Exception {
  const CloudNotFound(this.path);
  final String path;
  @override
  String toString() => 'CloudNotFound: $path';
}

class CloudError implements Exception {
  const CloudError(this.status, this.body);
  final int status;
  final String body;
  bool get retryable => status == 0 || status == 408 || status == 429 || status >= 500;
  @override
  String toString() => 'CloudError($status): ${body.length > 300 ? body.substring(0, 300) : body}';
}

typedef Progress = void Function(int sent, int total);

/// Path-based view of a cloud drive. Paths are relative to the account's
/// LoloScan root folder and use `/` separators, e.g. `backups/2026/x.bin`.
abstract class CloudStore {
  CloudProvider get provider;

  Future<CloudQuota?> quota();
  Future<List<CloudEntry>> list(String folder);
  Future<CloudEntry?> stat(String path);
  Future<void> createFolder(String path);

  /// Uploads with the provider's chunked/resumable protocol where it has one.
  Future<void> upload(String path, File file, {Progress? onProgress});
  Future<void> uploadBytes(String path, Uint8List bytes);
  Future<void> download(String path, File dest, {Progress? onProgress});

  /// Returns null when the file doesn't exist.
  Future<Uint8List?> readBytes(String path);
  Future<void> delete(String path);

  /// A share link for the file, when the provider supports one.
  Future<String?> shareLink(String path) async => null;

  /// Creates every missing folder of [path]'s parent chain.
  Future<void> ensureFolders(String path) async {
    final parts = path.split('/').where((s) => s.isNotEmpty).toList();
    var cur = '';
    for (final part in parts) {
      cur = cur.isEmpty ? part : '$cur/$part';
      if (await stat(cur) == null) await createFolder(cur);
    }
  }
}

String joinPath(String a, String b) {
  final l = a.endsWith('/') ? a.substring(0, a.length - 1) : a;
  final r = b.startsWith('/') ? b.substring(1) : b;
  if (l.isEmpty) return r;
  if (r.isEmpty) return l;
  return '$l/$r';
}

String parentOf(String path) {
  final i = path.lastIndexOf('/');
  return i <= 0 ? '' : path.substring(0, i);
}
