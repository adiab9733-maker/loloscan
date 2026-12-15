import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'authed_http.dart';
import 'cloud_store.dart';

/// Box Content API. Box addresses items by id, so paths are resolved folder
/// by folder (and cached) starting from a "LoloScan" folder in the user's
/// root. Files over 50 MB use Box chunked upload sessions with per-part
/// SHA-1 digests, as Box requires.
class BoxStore extends CloudStore {
  BoxStore(TokenSource tokens, {this.rootName = 'LoloScan', http.Client? client})
      : _h = AuthedHttp(tokens, client: client);
  final String rootName;
  final AuthedHttp _h;
  final _ids = <String, String>{};
  static const _api = 'https://api.box.com/2.0';
  static const _up = 'https://upload.box.com/api/2.0';
  static const chunkedThreshold = 50 * 1000 * 1000;

  @override
  CloudProvider get provider => CloudProvider.box;

  void _check(http.Response r, [String path = '']) {
    if (r.statusCode == 404) throw CloudNotFound(path);
    if (r.body.contains('storage_limit_exceeded')) throw const CloudQuotaExceeded();
    if (r.statusCode >= 400) throw CloudError(r.statusCode, r.body);
  }

  Future<List<Map<String, dynamic>>> _items(String folderId) async {
    final out = <Map<String, dynamic>>[];
    var offset = 0;
    while (true) {
      final r = await _h.call('GET',
          Uri.parse('$_api/folders/$folderId/items?fields=id,type,name,size,modified_at,sha1&limit=1000&offset=$offset'));
      _check(r);
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      final entries = (j['entries'] as List).cast<Map<String, dynamic>>();
      out.addAll(entries);
      offset += entries.length;
      if (entries.isEmpty || offset >= (j['total_count'] as int)) return out;
    }
  }

  Future<Map<String, dynamic>?> _child(String folderId, String name) async =>
      (await _items(folderId)).where((e) => e['name'] == name).firstOrNull;

  Future<String> _rootId() async {
    if (_ids.containsKey('')) return _ids['']!;
    final e = await _child('0', rootName);
    return _ids[''] = e?['id'] as String? ?? await _mkdir('0', rootName);
  }

  Future<String> _mkdir(String parent, String name) async {
    final r = await _h.call('POST', Uri.parse('$_api/folders'),
        headers: {'Content-Type': 'application/json'},
        body: utf8.encode(jsonEncode({'name': name, 'parent': {'id': parent}})));
    if (r.statusCode == 409) {
      final conflicts = (jsonDecode(r.body)['context_info']?['conflicts'] as List?) ?? const [];
      if (conflicts.isNotEmpty) return (conflicts.first as Map)['id'] as String;
    }
    _check(r);
    return jsonDecode(r.body)['id'] as String;
  }

  Future<Map<String, dynamic>?> _resolve(String path) async {
    var id = await _rootId();
    Map<String, dynamic>? m = {'id': id, 'type': 'folder'};
    var cur = '';
    for (final seg in path.split('/').where((s) => s.isNotEmpty)) {
      cur = joinPath(cur, seg);
      final cached = _ids[cur];
      if (cached != null) {
        id = cached;
        m = {'id': id, 'type': 'folder'};
        continue;
      }
      m = await _child(id, seg);
      if (m == null) return null;
      id = m['id'] as String;
      if (m['type'] == 'folder') _ids[cur] = id;
    }
    return m;
  }

  CloudEntry _entry(String path, Map<String, dynamic> m) => CloudEntry(
        path: path,
        id: m['id'] as String?,
        isFolder: m['type'] == 'folder',
        size: m['size'] as int?,
        modified: DateTime.tryParse('${m['modified_at'] ?? ''}'),
        etag: m['sha1'] as String?,
      );

  @override
  Future<CloudQuota?> quota() async {
    final r = await _h.call('GET', Uri.parse('$_api/users/me?fields=space_amount,space_used'));
    _check(r);
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    return CloudQuota(used: (j['space_used'] as num?)?.toInt(), total: (j['space_amount'] as num?)?.toInt());
  }

  @override
  Future<List<CloudEntry>> list(String folder) async {
    final f = await _resolve(folder);
    if (f == null) return const [];
    return [for (final m in await _items(f['id'] as String)) _entry(joinPath(folder, m['name'] as String), m)];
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
    _ids[path] = await _mkdir(parent['id'] as String, path.split('/').last);
  }

  @override
  Future<void> upload(String path, File file, {Progress? onProgress}) async {
    final total = await file.length();
    final parent = await _resolve(parentOf(path));
    if (parent == null) throw CloudNotFound(parentOf(path));
    final existing = await _child(parent['id'] as String, path.split('/').last);
    if (total >= chunkedThreshold) {
      await _chunked(path, file, total, parent['id'] as String, existing?['id'] as String?, onProgress);
      return;
    }
    final url = existing == null ? '$_up/files/content' : '$_up/files/${existing['id']}/content';
    final res = await _h.send(() => http.MultipartRequest('POST', Uri.parse(url))
      ..fields['attributes'] = jsonEncode({'name': path.split('/').last, 'parent': {'id': parent['id']}})
      ..files.add(http.MultipartFile('file', file.openRead(), total, filename: path.split('/').last)));
    _check(await http.Response.fromStream(res), path);
    onProgress?.call(total, total);
  }

  Future<void> _chunked(String path, File file, int total, String parentId, String? fileId, Progress? onProgress) async {
    final s = await _h.call('POST',
        Uri.parse(fileId == null ? '$_up/files/upload_sessions' : '$_up/files/$fileId/upload_sessions'),
        headers: {'Content-Type': 'application/json'},
        body: utf8.encode(jsonEncode({'folder_id': parentId, 'file_size': total, 'file_name': path.split('/').last})));
    _check(s, path);
    final session = jsonDecode(s.body) as Map<String, dynamic>;
    final partSize = session['part_size'] as int;
    final id = session['id'] as String;
    final parts = <Object?>[];
    final raf = await file.open();
    final digestOut = _DigestSink();
    final whole = sha1.startChunkedConversion(digestOut);
    try {
      for (var pos = 0; pos < total; pos += partSize) {
        final bytes = await raf.read(partSize);
        whole.add(bytes);
        final r = await _h.call('PUT', Uri.parse('$_up/files/upload_sessions/$id'), headers: {
          'Content-Type': 'application/octet-stream',
          'Digest': 'sha=${base64.encode(sha1.convert(bytes).bytes)}',
          'Content-Range': 'bytes $pos-${pos + bytes.length - 1}/$total',
        }, body: bytes);
        _check(r, path);
        parts.add(jsonDecode(r.body)['part']);
        onProgress?.call(pos + bytes.length, total);
      }
    } finally {
      await raf.close();
    }
    whole.close();
    final digest = digestOut.value!;
    final c = await _h.call('POST', Uri.parse('$_up/files/upload_sessions/$id/commit'),
        headers: {'Content-Type': 'application/json', 'Digest': 'sha=${base64.encode(digest.bytes)}'},
        body: utf8.encode(jsonEncode({'parts': parts})));
    _check(c, path);
  }

  @override
  Future<void> uploadBytes(String path, Uint8List bytes) async {
    final tmp = File('${Directory.systemTemp.path}/box_${DateTime.now().microsecondsSinceEpoch}');
    await tmp.writeAsBytes(bytes);
    try {
      await upload(path, tmp);
    } finally {
      await tmp.delete();
    }
  }

  @override
  Future<void> download(String path, File dest, {Progress? onProgress}) async {
    final b = await readBytes(path);
    if (b == null) throw CloudNotFound(path);
    await File('${dest.path}.part').writeAsBytes(b, flush: true);
    await File('${dest.path}.part').rename(dest.path);
    onProgress?.call(b.length, b.length);
  }

  @override
  Future<Uint8List?> readBytes(String path) async {
    final m = await _resolve(path);
    if (m == null) return null;
    final r = await _h.call('GET', Uri.parse('$_api/files/${m['id']}/content'));
    _check(r, path);
    return r.bodyBytes;
  }

  @override
  Future<void> delete(String path) async {
    final m = await _resolve(path);
    if (m == null) return;
    final r = m['type'] == 'folder'
        ? await _h.call('DELETE', Uri.parse('$_api/folders/${m['id']}?recursive=true'))
        : await _h.call('DELETE', Uri.parse('$_api/files/${m['id']}'));
    if (r.statusCode != 404) _check(r, path);
    _ids.remove(path);
  }

  @override
  Future<String?> shareLink(String path) async {
    final m = await _resolve(path);
    if (m == null) return null;
    final r = await _h.call('PUT', Uri.parse('$_api/files/${m['id']}?fields=shared_link'),
        headers: {'Content-Type': 'application/json'},
        body: utf8.encode(jsonEncode({'shared_link': {'access': 'open'}})));
    _check(r, path);
    return (jsonDecode(r.body)['shared_link'] as Map<String, dynamic>?)?['url'] as String?;
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}
