import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'authed_http.dart';
import 'cloud_store.dart';

/// LoloScan Cloud: Supabase Storage bucket `documents`, private, with row
/// level security that only allows `<auth.uid()>/…` paths (see
/// backend/supabase/migrations). The app holds only the publishable key and
/// the signed-in user's JWT, never a service-role key.
class SupabaseStore extends CloudStore {
  SupabaseStore({
    required this.url,
    required this.publishableKey,
    required this.userId,
    required TokenSource tokens,
    this.bucket = 'documents',
    http.Client? client,
  }) : _h = AuthedHttp(tokens, client: client, authFailure: _jwtRejected);

  // Only token problems; a row-level-security refusal also says 403 but
  // must surface as an error, not as "sign in again".
  static bool _jwtRejected(String body) =>
      RegExp(r'jwt expired|jwt malformed|Invalid Compact JWS|invalid signature|InvalidJWT|exp claim', caseSensitive: false)
          .hasMatch(body);

  /// Supabase Storage only accepts a limited ASCII set in object keys, so
  /// names with Arabic (or other) characters are stored as `!u!<base64url>`
  /// and decoded again when listed. ASCII-safe names are kept as they are.
  static final _safe = RegExp(r"^[A-Za-z0-9_/!\-.*'() &$@=;:+,?]*$");
  static String encodeSegment(String s) =>
      _safe.hasMatch(s) && !s.startsWith('!u!') ? s : '!u!${base64Url.encode(utf8.encode(s)).replaceAll('=', '')}';
  static String decodeSegment(String s) {
    if (!s.startsWith('!u!')) return s;
    final b = s.substring(3);
    return utf8.decode(base64Url.decode(b.padRight((b.length + 3) ~/ 4 * 4, '=')));
  }

  final String url;
  final String publishableKey;
  final String userId;
  final String bucket;
  final AuthedHttp _h;

  @override
  CloudProvider get provider => CloudProvider.supabase;

  String _key(String path) =>
      [userId, ...path.split('/').where((s) => s.isNotEmpty).map(encodeSegment)].join('/');
  Uri _obj(String path, [String kind = 'object']) =>
      Uri.parse('$url/storage/v1/$kind/$bucket/${_key(path).split('/').map(Uri.encodeComponent).join('/')}');
  Map<String, String> get _hdr => {'apikey': publishableKey};

  void _check(http.Response r, [String path = '']) {
    if (r.statusCode == 404 || (r.statusCode == 400 && r.body.contains('not_found'))) throw CloudNotFound(path);
    if (r.statusCode == 413 || r.body.contains('quota')) throw const CloudQuotaExceeded();
    if (r.statusCode >= 400) throw CloudError(r.statusCode, r.body);
  }

  @override
  Future<CloudQuota?> quota() async {
    // public.storage_used_bytes() sums the caller's own objects (RLS-scoped).
    final r = await _h.call('POST', Uri.parse('$url/rest/v1/rpc/storage_used_bytes'),
        headers: {..._hdr, 'Content-Type': 'application/json'}, body: utf8.encode('{}'));
    if (r.statusCode >= 400) return null;
    return CloudQuota(used: int.tryParse(r.body.trim()));
  }

  @override
  Future<List<CloudEntry>> list(String folder) async {
    final out = <CloudEntry>[];
    var offset = 0;
    while (true) {
      final r = await _h.call('POST', Uri.parse('$url/storage/v1/object/list/$bucket'),
          headers: {..._hdr, 'Content-Type': 'application/json'},
          body: utf8.encode(jsonEncode({'prefix': _key(folder), 'limit': 1000, 'offset': offset})));
      _check(r, folder);
      final items = (jsonDecode(r.body) as List).cast<Map<String, dynamic>>();
      for (final m in items) {
        if (m['name'] == '.emptyFolderPlaceholder') continue;
        final meta = m['metadata'] as Map<String, dynamic>?;
        out.add(CloudEntry(
          path: joinPath(folder, decodeSegment(m['name'] as String)),
          isFolder: m['id'] == null,
          size: meta?['size'] as int?,
          modified: DateTime.tryParse('${m['updated_at'] ?? ''}'),
          etag: meta?['eTag'] as String?,
          id: m['id'] as String?,
        ));
      }
      if (items.length < 1000) return out;
      offset += items.length;
    }
  }

  @override
  Future<CloudEntry?> stat(String path) async {
    final name = path.split('/').last;
    final siblings = await list(parentOf(path));
    return siblings.where((e) => e.name == name).firstOrNull;
  }

  @override
  Future<void> createFolder(String path) async {} // prefixes need no creation

  @override
  Future<void> ensureFolders(String path) async {}

  @override
  Future<void> upload(String path, File file, {Progress? onProgress}) async {
    // Streamed from disk (no whole-file buffer); re-opened if a token
    // refresh forces a second attempt.
    final total = await file.length();
    final res = await _h.send(() {
      var sent = 0;
      final req = http.StreamedRequest('POST', _obj(path))
        ..headers.addAll({..._hdr, 'Content-Type': 'application/octet-stream', 'x-upsert': 'true'})
        ..contentLength = total;
      file.openRead().listen((c) {
        sent += c.length;
        onProgress?.call(sent, total);
        req.sink.add(c);
      }, onDone: req.sink.close, onError: req.sink.addError, cancelOnError: true);
      return req;
    });
    _check(await http.Response.fromStream(res), path);
  }

  @override
  Future<void> uploadBytes(String path, Uint8List bytes) async {
    final r = await _h.call('POST', _obj(path),
        headers: {..._hdr, 'Content-Type': 'application/octet-stream', 'x-upsert': 'true'}, body: bytes);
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
    final r = await _h.call('GET', _obj(path, 'object/authenticated'), headers: _hdr);
    if (r.statusCode == 404 || (r.statusCode == 400 && r.body.contains('not_found'))) return null;
    _check(r, path);
    return r.bodyBytes;
  }

  @override
  Future<void> delete(String path) async {
    final r = await _h.call('DELETE', Uri.parse('$url/storage/v1/object/$bucket'),
        headers: {..._hdr, 'Content-Type': 'application/json'},
        body: utf8.encode(jsonEncode({'prefixes': [_key(path)]})));
    _check(r, path);
  }

  /// Expiring signed URL (default 1 hour) instead of a public link.
  @override
  Future<String?> shareLink(String path, {Duration ttl = const Duration(hours: 1)}) async {
    final r = await _h.call('POST', _obj(path, 'object/sign'),
        headers: {..._hdr, 'Content-Type': 'application/json'},
        body: utf8.encode(jsonEncode({'expiresIn': ttl.inSeconds})));
    _check(r, path);
    final signed = jsonDecode(r.body)['signedURL'] as String?;
    return signed == null ? null : '$url/storage/v1$signed';
  }
}
