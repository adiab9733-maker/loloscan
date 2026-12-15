import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'authed_http.dart';
import 'cloud_store.dart';

/// Dropbox API v2 with an "App folder" app: paths are relative to
/// Apps/LoloScan, so LoloScan can't read the rest of the user's Dropbox.
/// Files over 8 MiB use upload sessions.
class DropboxStore extends CloudStore {
  DropboxStore(TokenSource tokens, {http.Client? client}) : _h = AuthedHttp(tokens, client: client);
  final AuthedHttp _h;
  static const _rpc = 'https://api.dropboxapi.com/2';
  static const _content = 'https://content.dropboxapi.com/2';
  static const part = 8 * 1024 * 1024;

  @override
  CloudProvider get provider => CloudProvider.dropbox;

  static String _p(String path) {
    final s = path.split('/').where((x) => x.isNotEmpty).join('/');
    return s.isEmpty ? '' : '/$s';
  }

  /// Dropbox-API-Arg must be ASCII: escape everything else as \uXXXX.
  static String apiArg(Object json) => jsonEncode(json).replaceAllMapped(
      RegExp(r'[^\x00-\x7F]'), (m) => '\\u${m[0]!.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}');

  Future<http.Response> _rpcCall(String route, Object body) => _h.call('POST', Uri.parse('$_rpc/$route'),
      headers: {'Content-Type': 'application/json'}, body: utf8.encode(jsonEncode(body)));

  bool _notFound(http.Response r) => r.statusCode == 409 && r.body.contains('not_found');

  void _check(http.Response r, [String path = '']) {
    if (_notFound(r)) throw CloudNotFound(path);
    if (r.body.contains('insufficient_space')) throw const CloudQuotaExceeded();
    if (r.statusCode >= 400) throw CloudError(r.statusCode, r.body);
  }

  CloudEntry _entry(String path, Map<String, dynamic> m) => CloudEntry(
        path: path,
        id: m['id'] as String?,
        isFolder: m['.tag'] == 'folder',
        size: m['size'] as int?,
        modified: DateTime.tryParse('${m['server_modified'] ?? ''}'),
        etag: m['content_hash'] as String?,
      );

  @override
  Future<CloudQuota?> quota() async {
    final r = await _h.call('POST', Uri.parse('$_rpc/users/get_space_usage'));
    _check(r);
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    return CloudQuota(used: j['used'] as int?, total: (j['allocation'] as Map<String, dynamic>?)?['allocated'] as int?);
  }

  @override
  Future<List<CloudEntry>> list(String folder) async {
    var r = await _rpcCall('files/list_folder', {'path': _p(folder), 'limit': 2000});
    if (_notFound(r)) return const [];
    _check(r, folder);
    final out = <CloudEntry>[];
    while (true) {
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      for (final m in (j['entries'] as List).cast<Map<String, dynamic>>()) {
        out.add(_entry(joinPath(folder, m['name'] as String), m));
      }
      if (j['has_more'] != true) break;
      r = await _rpcCall('files/list_folder/continue', {'cursor': j['cursor']});
      _check(r, folder);
    }
    return out;
  }

  @override
  Future<CloudEntry?> stat(String path) async {
    if (_p(path).isEmpty) return CloudEntry(path: '', isFolder: true);
    final r = await _rpcCall('files/get_metadata', {'path': _p(path)});
    if (_notFound(r)) return null;
    _check(r, path);
    return _entry(path, jsonDecode(r.body) as Map<String, dynamic>);
  }

  @override
  Future<void> createFolder(String path) async {
    final r = await _rpcCall('files/create_folder_v2', {'path': _p(path), 'autorename': false});
    if (r.statusCode == 409 && r.body.contains('conflict')) return; // exists
    _check(r, path);
  }

  @override
  Future<void> upload(String path, File file, {Progress? onProgress}) async {
    final total = await file.length();
    final commit = {'path': _p(path), 'mode': 'overwrite', 'mute': true};
    if (total <= part) {
      final r = await _h.call('POST', Uri.parse('$_content/files/upload'),
          headers: {'Content-Type': 'application/octet-stream', 'Dropbox-API-Arg': apiArg(commit)},
          body: await file.readAsBytes());
      _check(r, path);
      onProgress?.call(total, total);
      return;
    }
    final raf = await file.open();
    try {
      final start = await _h.call('POST', Uri.parse('$_content/files/upload_session/start'),
          headers: {'Content-Type': 'application/octet-stream', 'Dropbox-API-Arg': apiArg({'close': false})},
          body: await raf.read(part));
      _check(start, path);
      final session = jsonDecode(start.body)['session_id'] as String;
      var pos = part;
      onProgress?.call(pos, total);
      while (total - pos > part) {
        final r = await _h.call('POST', Uri.parse('$_content/files/upload_session/append_v2'),
            headers: {
              'Content-Type': 'application/octet-stream',
              'Dropbox-API-Arg': apiArg({'cursor': {'session_id': session, 'offset': pos}, 'close': false}),
            },
            body: await raf.read(part));
        if (r.statusCode == 409 && r.body.contains('incorrect_offset')) {
          // Resume from the offset Dropbox actually has.
          pos = (jsonDecode(r.body)['error']['correct_offset'] as num).toInt();
          await raf.setPosition(pos);
          continue;
        }
        _check(r, path);
        pos += part;
        onProgress?.call(pos, total);
      }
      final rest = await raf.read(min(part, total - pos));
      final fin = await _h.call('POST', Uri.parse('$_content/files/upload_session/finish'),
          headers: {
            'Content-Type': 'application/octet-stream',
            'Dropbox-API-Arg': apiArg({'cursor': {'session_id': session, 'offset': pos}, 'commit': commit}),
          },
          body: rest);
      _check(fin, path);
      onProgress?.call(total, total);
    } finally {
      await raf.close();
    }
  }

  @override
  Future<void> uploadBytes(String path, Uint8List bytes) async {
    final r = await _h.call('POST', Uri.parse('$_content/files/upload'),
        headers: {
          'Content-Type': 'application/octet-stream',
          'Dropbox-API-Arg': apiArg({'path': _p(path), 'mode': 'overwrite', 'mute': true}),
        },
        body: bytes);
    _check(r, path);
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
    final r = await _h.call('POST', Uri.parse('$_content/files/download'),
        headers: {'Dropbox-API-Arg': apiArg({'path': _p(path)})});
    if (_notFound(r)) return null;
    _check(r, path);
    return r.bodyBytes;
  }

  @override
  Future<void> delete(String path) async {
    final r = await _rpcCall('files/delete_v2', {'path': _p(path)});
    if (!_notFound(r)) _check(r, path);
  }

  /// Revokes the access token (used on disconnect).
  Future<void> revoke() async {
    await _h.call('POST', Uri.parse('$_rpc/auth/token/revoke'));
  }

  @override
  Future<String?> shareLink(String path) async {
    final r = await _rpcCall('sharing/create_shared_link_with_settings', {'path': _p(path)});
    if (r.statusCode == 409 && r.body.contains('shared_link_already_exists')) {
      final l = await _rpcCall('sharing/list_shared_links', {'path': _p(path), 'direct_only': true});
      _check(l, path);
      final links = (jsonDecode(l.body)['links'] as List).cast<Map<String, dynamic>>();
      return links.firstOrNull?['url'] as String?;
    }
    _check(r, path);
    return jsonDecode(r.body)['url'] as String?;
  }
}
