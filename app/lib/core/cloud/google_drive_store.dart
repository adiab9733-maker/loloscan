import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'authed_http.dart';
import 'cloud_store.dart';

/// Google Drive v3 REST with the `drive.file` scope: LoloScan only sees the
/// files and folders it created (inside "LoloScan" in My Drive), never the
/// rest of the user's Drive. Uploads use resumable sessions in 8 MiB chunks
/// and resume from the last byte Google confirmed after a network drop.
class GoogleDriveStore extends CloudStore {
  GoogleDriveStore(TokenSource tokens, {this.rootName = 'LoloScan', http.Client? client})
      : _h = AuthedHttp(tokens, client: client);

  final String rootName;
  final AuthedHttp _h;
  final _ids = <String, String>{};
  static const _api = 'https://www.googleapis.com/drive/v3';
  static const _upload = 'https://www.googleapis.com/upload/drive/v3';
  static const _folderMime = 'application/vnd.google-apps.folder';
  static const chunk = 8 * 1024 * 1024; // multiple of 256 KiB, as required
  static const _fields = 'id,name,mimeType,size,modifiedTime,md5Checksum';

  @override
  CloudProvider get provider => CloudProvider.googleDrive;

  void _check(http.Response r, [String path = '']) {
    if (r.statusCode == 404) throw CloudNotFound(path);
    if (r.statusCode == 403 && r.body.contains('storageQuotaExceeded')) throw const CloudQuotaExceeded();
    if (r.statusCode >= 400) throw CloudError(r.statusCode, r.body);
  }

  static String _q(String s) => s.replaceAll(r'\', r'\\').replaceAll("'", r"\'");

  Future<Map<String, dynamic>?> _child(String parentId, String name) async {
    final r = await _h.call('GET', Uri.parse(_api).replace(path: '/drive/v3/files', queryParameters: {
      'q': "'${_q(parentId)}' in parents and name = '${_q(name)}' and trashed = false",
      'fields': 'files($_fields)',
      'spaces': 'drive',
    }));
    _check(r);
    final files = (jsonDecode(r.body)['files'] as List).cast<Map<String, dynamic>>();
    return files.firstOrNull;
  }

  Future<String> _rootId() async {
    final cached = _ids[''];
    if (cached != null) return cached;
    final existing = await _child('root', rootName);
    final id = existing?['id'] as String? ?? await _mkdir('root', rootName);
    return _ids[''] = id;
  }

  Future<String> _mkdir(String parentId, String name) async {
    final r = await _h.call('POST', Uri.parse('$_api/files?fields=id'),
        headers: {'Content-Type': 'application/json'},
        body: utf8.encode(jsonEncode({'name': name, 'mimeType': _folderMime, 'parents': [parentId]})));
    _check(r);
    return jsonDecode(r.body)['id'] as String;
  }

  /// Resolves a path to its Drive file metadata, or null.
  Future<Map<String, dynamic>?> _resolve(String path) async {
    var id = await _rootId();
    Map<String, dynamic>? meta = {'id': id, 'mimeType': _folderMime};
    var cur = '';
    for (final seg in path.split('/').where((s) => s.isNotEmpty)) {
      cur = joinPath(cur, seg);
      meta = await _child(id, seg);
      if (meta == null) return null;
      id = meta['id'] as String;
      if (meta['mimeType'] == _folderMime) _ids[cur] = id;
    }
    return meta;
  }

  CloudEntry _entry(String path, Map<String, dynamic> m) => CloudEntry(
        path: path,
        id: m['id'] as String?,
        isFolder: m['mimeType'] == _folderMime,
        size: int.tryParse('${m['size'] ?? ''}'),
        modified: DateTime.tryParse('${m['modifiedTime'] ?? ''}'),
        etag: m['md5Checksum'] as String?,
      );

  @override
  Future<CloudQuota?> quota() async {
    final r = await _h.call('GET', Uri.parse('$_api/about?fields=storageQuota'));
    _check(r);
    final q = jsonDecode(r.body)['storageQuota'] as Map<String, dynamic>;
    return CloudQuota(used: int.tryParse('${q['usage']}'), total: int.tryParse('${q['limit'] ?? ''}'));
  }

  @override
  Future<List<CloudEntry>> list(String folder) async {
    final f = await _resolve(folder);
    if (f == null) return const [];
    final out = <CloudEntry>[];
    String? page;
    do {
      final r = await _h.call('GET', Uri.parse(_api).replace(path: '/drive/v3/files', queryParameters: {
        'q': "'${f['id']}' in parents and trashed = false",
        'fields': 'nextPageToken,files($_fields)',
        'pageSize': '1000',
        'pageToken': ?page,
      }));
      _check(r);
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      for (final m in (j['files'] as List).cast<Map<String, dynamic>>()) {
        out.add(_entry(joinPath(folder, m['name'] as String), m));
      }
      page = j['nextPageToken'] as String?;
    } while (page != null);
    return out;
  }

  @override
  Future<CloudEntry?> stat(String path) async {
    final m = await _resolve(path);
    return m == null ? null : _entry(path, m);
  }

  @override
  Future<void> createFolder(String path) async {
    final parent = await _resolve(parentOf(path));
    if (parent == null) throw CloudNotFound(parentOf(path));
    final name = path.split('/').last;
    if (await _child(parent['id'] as String, name) == null) await _mkdir(parent['id'] as String, name);
  }

  Future<Uri> _session(String path, int size) async {
    final existing = await _resolve(path);
    final parent = await _resolve(parentOf(path));
    if (parent == null) throw CloudNotFound(parentOf(path));
    final r = existing != null
        ? await _h.call('PATCH', Uri.parse('$_upload/files/${existing['id']}?uploadType=resumable'),
            headers: {'X-Upload-Content-Length': '$size', 'Content-Type': 'application/json'}, body: utf8.encode('{}'))
        : await _h.call('POST', Uri.parse('$_upload/files?uploadType=resumable'),
            headers: {'X-Upload-Content-Length': '$size', 'Content-Type': 'application/json'},
            body: utf8.encode(jsonEncode({'name': path.split('/').last, 'parents': [parent['id']]})));
    _check(r, path);
    return Uri.parse(r.headers['location']!);
  }

  @override
  Future<void> upload(String path, File file, {Progress? onProgress}) async {
    final total = await file.length();
    final session = await _session(path, total);
    final raf = await file.open();
    try {
      var pos = 0;
      var failures = 0;
      while (true) {
        final n = min(chunk, total - pos);
        await raf.setPosition(pos);
        final bytes = await raf.read(n);
        http.Response r;
        try {
          r = await _h.call('PUT', session, headers: {
            'Content-Range': total == 0 ? 'bytes */0' : 'bytes $pos-${pos + n - 1}/$total',
          }, body: bytes);
        } on SocketException {
          if (++failures > 5) rethrow;
          await Future<void>.delayed(Duration(seconds: 1 << failures));
          pos = await _confirmed(session, total);
          continue;
        }
        if (r.statusCode == 308) {
          pos = _rangeEnd(r.headers['range']);
          onProgress?.call(pos, total);
          continue;
        }
        if (r.statusCode >= 500 && ++failures <= 5) {
          await Future<void>.delayed(Duration(seconds: 1 << failures));
          pos = await _confirmed(session, total);
          continue;
        }
        _check(r, path);
        onProgress?.call(total, total);
        return;
      }
    } finally {
      await raf.close();
    }
  }

  static int _rangeEnd(String? range) => range == null ? 0 : int.parse(range.split('-').last) + 1;

  Future<int> _confirmed(Uri session, int total) async {
    final r = await _h.call('PUT', session, headers: {'Content-Range': 'bytes */$total'});
    return r.statusCode == 308 ? _rangeEnd(r.headers['range']) : total;
  }

  @override
  Future<void> uploadBytes(String path, Uint8List bytes) async {
    final tmp = File('${Directory.systemTemp.path}/gd_${DateTime.now().microsecondsSinceEpoch}');
    await tmp.writeAsBytes(bytes);
    try {
      await upload(path, tmp);
    } finally {
      await tmp.delete();
    }
  }

  @override
  Future<void> download(String path, File dest, {Progress? onProgress}) async {
    final m = await _resolve(path);
    if (m == null) throw CloudNotFound(path);
    final res = await _h.send(() => http.Request('GET', Uri.parse('$_api/files/${m['id']}?alt=media')));
    if (res.statusCode >= 400) _check(await http.Response.fromStream(res), path);
    final tmp = File('${dest.path}.part');
    final sink = tmp.openWrite();
    var got = 0;
    try {
      await for (final c in res.stream) {
        sink.add(c);
        got += c.length;
        onProgress?.call(got, res.contentLength ?? -1);
      }
    } finally {
      await sink.close();
    }
    await tmp.rename(dest.path);
  }

  @override
  Future<Uint8List?> readBytes(String path) async {
    final m = await _resolve(path);
    if (m == null) return null;
    final r = await _h.call('GET', Uri.parse('$_api/files/${m['id']}?alt=media'));
    _check(r, path);
    return r.bodyBytes;
  }

  @override
  Future<void> delete(String path) async {
    final m = await _resolve(path);
    if (m == null) return;
    final r = await _h.call('DELETE', Uri.parse('$_api/files/${m['id']}'));
    if (r.statusCode != 404) _check(r, path);
    _ids.remove(path);
  }

  @override
  Future<String?> shareLink(String path) async {
    final m = await _resolve(path);
    if (m == null) return null;
    final r = await _h.call('GET', Uri.parse('$_api/files/${m['id']}?fields=webViewLink'));
    _check(r, path);
    return jsonDecode(r.body)['webViewLink'] as String?;
  }
}
