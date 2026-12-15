import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'authed_http.dart';
import 'cloud_store.dart';

/// Microsoft OneDrive through Microsoft Graph, scope `Files.ReadWrite.AppFolder`
/// (LoloScan's own app folder: Apps/LoloScan) — LoloScan never sees the rest
/// of the user's OneDrive. Files over 4 MiB use upload sessions in 10 MiB
/// fragments (multiples of 320 KiB, as Graph requires).
class OneDriveStore extends CloudStore {
  OneDriveStore(TokenSource tokens, {http.Client? client}) : _h = AuthedHttp(tokens, client: client);
  final AuthedHttp _h;
  static const _base = 'https://graph.microsoft.com/v1.0/me/drive';
  static const fragment = 32 * 320 * 1024;

  @override
  CloudProvider get provider => CloudProvider.oneDrive;

  /// `special/approot` addresses the app folder.
  String _item(String path) {
    final segs = path.split('/').where((s) => s.isNotEmpty).map(Uri.encodeComponent).join('/');
    return segs.isEmpty ? '$_base/special/approot' : '$_base/special/approot:/$segs:';
  }

  void _check(http.Response r, [String path = '']) {
    if (r.statusCode == 404) throw CloudNotFound(path);
    if (r.statusCode == 507 || r.body.contains('quotaLimitReached')) throw const CloudQuotaExceeded();
    if (r.statusCode >= 400) throw CloudError(r.statusCode, r.body);
  }

  CloudEntry _entry(String path, Map<String, dynamic> m) => CloudEntry(
        path: path,
        id: m['id'] as String?,
        isFolder: m.containsKey('folder'),
        size: m['size'] as int?,
        modified: DateTime.tryParse('${m['lastModifiedDateTime'] ?? ''}'),
        etag: m['eTag'] as String?,
      );

  @override
  Future<CloudQuota?> quota() async {
    final r = await _h.call('GET', Uri.parse('$_base?select=quota'));
    _check(r);
    final q = jsonDecode(r.body)['quota'] as Map<String, dynamic>;
    return CloudQuota(used: q['used'] as int?, total: q['total'] as int?);
  }

  @override
  Future<List<CloudEntry>> list(String folder) async {
    final out = <CloudEntry>[];
    Uri? next = Uri.parse('${_item(folder)}/children?\$top=999');
    while (next != null) {
      final r = await _h.call('GET', next);
      if (r.statusCode == 404) return const [];
      _check(r, folder);
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      for (final m in (j['value'] as List).cast<Map<String, dynamic>>()) {
        out.add(_entry(joinPath(folder, m['name'] as String), m));
      }
      final link = j['@odata.nextLink'] as String?;
      next = link == null ? null : Uri.parse(link);
    }
    return out;
  }

  @override
  Future<CloudEntry?> stat(String path) async {
    final r = await _h.call('GET', Uri.parse(_item(path)));
    if (r.statusCode == 404) return null;
    _check(r, path);
    return _entry(path, jsonDecode(r.body) as Map<String, dynamic>);
  }

  @override
  Future<void> createFolder(String path) async {
    final r = await _h.call('POST', Uri.parse('${_item(parentOf(path))}/children'),
        headers: {'Content-Type': 'application/json'},
        body: utf8.encode(jsonEncode({
          'name': path.split('/').last,
          'folder': <String, Object>{},
          '@microsoft.graph.conflictBehavior': 'replace',
        })));
    _check(r, path);
  }

  @override
  Future<void> upload(String path, File file, {Progress? onProgress}) async {
    final total = await file.length();
    if (total <= 4 * 1024 * 1024) {
      final r = await _h.call('PUT', Uri.parse('${_item(path)}/content'), body: await file.readAsBytes());
      _check(r, path);
      onProgress?.call(total, total);
      return;
    }
    final s = await _h.call('POST', Uri.parse('${_item(path)}/createUploadSession'),
        headers: {'Content-Type': 'application/json'},
        body: utf8.encode(jsonEncode({'item': {'@microsoft.graph.conflictBehavior': 'replace'}})));
    _check(s, path);
    final uploadUrl = Uri.parse(jsonDecode(s.body)['uploadUrl'] as String);
    final raf = await file.open();
    final plain = http.Client(); // the session URL is pre-authenticated
    try {
      var pos = 0;
      var failures = 0;
      while (pos < total) {
        final n = min(fragment, total - pos);
        await raf.setPosition(pos);
        final bytes = await raf.read(n);
        final req = http.Request('PUT', uploadUrl)
          ..headers['Content-Range'] = 'bytes $pos-${pos + n - 1}/$total'
          ..bodyBytes = bytes;
        http.Response r;
        try {
          r = await http.Response.fromStream(await plain.send(req));
        } on SocketException {
          if (++failures > 5) rethrow;
          pos = await _resume(plain, uploadUrl, pos);
          continue;
        }
        if (r.statusCode == 202) {
          final ranges = (jsonDecode(r.body)['nextExpectedRanges'] as List).cast<String>();
          pos = ranges.isEmpty ? pos + n : int.parse(ranges.first.split('-').first);
        } else if (r.statusCode == 200 || r.statusCode == 201) {
          pos = total;
        } else if (r.statusCode >= 500 && ++failures <= 5) {
          pos = await _resume(plain, uploadUrl, pos);
          continue;
        } else {
          _check(r, path);
        }
        onProgress?.call(pos, total);
      }
    } finally {
      plain.close();
      await raf.close();
    }
  }

  Future<int> _resume(http.Client c, Uri session, int fallback) async {
    await Future<void>.delayed(const Duration(seconds: 2));
    final r = await c.get(session);
    if (r.statusCode != 200) return fallback;
    final ranges = (jsonDecode(r.body)['nextExpectedRanges'] as List?)?.cast<String>() ?? const [];
    return ranges.isEmpty ? fallback : int.parse(ranges.first.split('-').first);
  }

  @override
  Future<void> uploadBytes(String path, Uint8List bytes) async {
    final r = await _h.call('PUT', Uri.parse('${_item(path)}/content'), body: bytes);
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
    final r = await _h.call('GET', Uri.parse('${_item(path)}/content'));
    if (r.statusCode == 404) return null;
    _check(r, path);
    return r.bodyBytes;
  }

  @override
  Future<void> delete(String path) async {
    final r = await _h.call('DELETE', Uri.parse(_item(path)));
    if (r.statusCode != 404) _check(r, path);
  }

  @override
  Future<String?> shareLink(String path) async {
    final r = await _h.call('POST', Uri.parse('${_item(path)}/createLink'),
        headers: {'Content-Type': 'application/json'}, body: utf8.encode(jsonEncode({'type': 'view', 'scope': 'anonymous'})));
    _check(r, path);
    return (jsonDecode(r.body)['link'] as Map<String, dynamic>)['webUrl'] as String?;
  }
}
