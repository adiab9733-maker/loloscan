import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import 'cloud_store.dart';

/// WebDAV (RFC 4918) — also Nextcloud/ownCloud, whose files live under
/// `https://host/remote.php/dav/files/<user>/`. Authenticates with an app
/// password over HTTPS (plain http is refused except for localhost).
class WebDavStore extends CloudStore {
  WebDavStore({
    required this.baseUrl,
    required this.username,
    required String password,
    this.root = 'LoloScan',
    this.provider = CloudProvider.webdav,
    http.Client? client,
  })  : _auth = 'Basic ${base64.encode(utf8.encode('$username:$password'))}',
        _http = client ?? http.Client() {
    final u = Uri.parse(baseUrl);
    final local = u.host == 'localhost' || u.host == '127.0.0.1';
    if (u.scheme != 'https' && !local) throw ArgumentError('WebDAV requires https');
  }

  /// Nextcloud convenience: server URL + user -> the DAV files endpoint.
  factory WebDavStore.nextcloud({required String server, required String username, required String appPassword}) =>
      WebDavStore(
        baseUrl: '${server.replaceAll(RegExp(r'/+$'), '')}/remote.php/dav/files/${Uri.encodeComponent(username)}',
        username: username,
        password: appPassword,
        provider: CloudProvider.nextcloud,
      );

  final String baseUrl;
  final String username;
  final String root;
  @override
  final CloudProvider provider;
  final String _auth;
  final http.Client _http;

  Uri _uri(String path) {
    final segs = [...root.split('/'), ...path.split('/')].where((s) => s.isNotEmpty).map(Uri.encodeComponent);
    final b = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    return Uri.parse('$b/${segs.join('/')}');
  }

  Future<http.Response> _send(String method, String path,
      {Map<String, String>? headers, Object? body, bool allow404 = false}) async {
    final req = http.Request(method, _uri(path))
      ..headers.addAll({'Authorization': _auth, ...?headers});
    if (body is String) req.body = body;
    if (body is List<int>) req.bodyBytes = body;
    final res = await http.Response.fromStream(await _http.send(req));
    _check(res, allow404: allow404, path: path);
    return res;
  }

  void _check(http.BaseResponse res, {bool allow404 = false, String path = ''}) {
    final s = res.statusCode;
    if (s == 401 || s == 403) throw CloudAuthExpired('WebDAV $s');
    if (s == 507) throw const CloudQuotaExceeded();
    if (s == 404 && allow404) return;
    if (s == 404) throw CloudNotFound(path);
    if (s >= 400) throw CloudError(s, res is http.Response ? res.body : '');
  }

  static const _propfind = '<?xml version="1.0"?><d:propfind xmlns:d="DAV:"><d:prop>'
      '<d:resourcetype/><d:getcontentlength/><d:getlastmodified/><d:getetag/>'
      '<d:quota-available-bytes/><d:quota-used-bytes/></d:prop></d:propfind>';

  Future<List<(String href, XmlElement prop)>> _propfindReq(String path, int depth) async {
    final res = await _send('PROPFIND', path,
        headers: {'Depth': '$depth', 'Content-Type': 'application/xml'}, body: _propfind, allow404: true);
    if (res.statusCode == 404) return const [];
    final doc = XmlDocument.parse(utf8.decode(res.bodyBytes));
    final out = <(String, XmlElement)>[];
    for (final r in doc.findAllElements('response', namespaceUri: 'DAV:')) {
      final href = r.findElements('href', namespaceUri: 'DAV:').first.innerText.trim();
      for (final ps in r.findElements('propstat', namespaceUri: 'DAV:')) {
        final status = ps.findElements('status', namespaceUri: 'DAV:').firstOrNull?.innerText ?? '';
        if (!status.contains(' 200 ')) continue;
        out.add((href, ps.findElements('prop', namespaceUri: 'DAV:').first));
      }
    }
    return out;
  }

  CloudEntry _entry(String path, XmlElement prop) {
    String? t(String n) => prop.findElements(n, namespaceUri: 'DAV:').firstOrNull?.innerText;
    final isFolder =
        prop.findElements('resourcetype', namespaceUri: 'DAV:').firstOrNull?.findElements('collection', namespaceUri: 'DAV:').isNotEmpty ??
            false;
    final lm = t('getlastmodified');
    return CloudEntry(
      path: path,
      isFolder: isFolder,
      size: int.tryParse(t('getcontentlength') ?? ''),
      modified: lm == null ? null : HttpDate.parse(lm),
      etag: t('getetag'),
    );
  }

  @override
  Future<CloudQuota?> quota() async {
    final r = await _propfindReq('', 0);
    if (r.isEmpty) return null;
    String? t(String n) => r.first.$2.findElements(n, namespaceUri: 'DAV:').firstOrNull?.innerText;
    final used = int.tryParse(t('quota-used-bytes') ?? '');
    final avail = int.tryParse(t('quota-available-bytes') ?? '');
    if (used == null && avail == null) return null;
    return CloudQuota(used: used, total: (used != null && avail != null && avail >= 0) ? used + avail : null);
  }

  @override
  Future<List<CloudEntry>> list(String folder) async {
    List<String> segs(Uri u) => u.pathSegments.where((s) => s.isNotEmpty).toList();
    final self = segs(_uri(folder)).join('/');
    final r = await _propfindReq(folder, 1);
    return [
      for (final (href, prop) in r)
        if (segs(Uri.parse(href)).join('/') != self) _entry(joinPath(folder, segs(Uri.parse(href)).last), prop),
    ];
  }

  @override
  Future<CloudEntry?> stat(String path) async {
    final r = await _propfindReq(path, 0);
    return r.isEmpty ? null : _entry(path, r.first.$2);
  }

  @override
  Future<void> ensureFolders(String path) async {
    if (await stat('') == null) await createFolder(''); // the LoloScan root
    await super.ensureFolders(path);
  }

  @override
  Future<void> createFolder(String path) async {
    final res = await _send('MKCOL', path, allow404: false).catchError((Object e) {
      if (e is CloudError && e.status == 405) return http.Response('', 405); // already exists
      throw e;
    });
    if (res.statusCode >= 400 && res.statusCode != 405) throw CloudError(res.statusCode, res.body);
  }

  @override
  Future<void> upload(String path, File file, {Progress? onProgress}) async {
    final total = await file.length();
    var sent = 0;
    final req = http.StreamedRequest('PUT', _uri(path))
      ..headers.addAll({'Authorization': _auth, 'Content-Type': 'application/octet-stream'})
      ..contentLength = total;
    final send = _http.send(req);
    await for (final chunk in file.openRead()) {
      req.sink.add(chunk);
      sent += chunk.length;
      onProgress?.call(sent, total);
    }
    await req.sink.close();
    final res = await http.Response.fromStream(await send);
    _check(res, path: path);
  }

  @override
  Future<void> uploadBytes(String path, Uint8List bytes) async {
    await _send('PUT', path, headers: {'Content-Type': 'application/octet-stream'}, body: bytes);
  }

  @override
  Future<void> download(String path, File dest, {Progress? onProgress}) async {
    final req = http.Request('GET', _uri(path))..headers['Authorization'] = _auth;
    final res = await _http.send(req);
    _check(res, path: path);
    final total = res.contentLength ?? -1;
    var got = 0;
    final tmp = File('${dest.path}.part');
    final sink = tmp.openWrite();
    try {
      await for (final c in res.stream) {
        sink.add(c);
        got += c.length;
        onProgress?.call(got, total);
      }
    } finally {
      await sink.close();
    }
    await tmp.rename(dest.path);
  }

  @override
  Future<Uint8List?> readBytes(String path) async {
    final res = await _send('GET', path, allow404: true);
    return res.statusCode == 404 ? null : res.bodyBytes;
  }

  @override
  Future<void> delete(String path) async {
    await _send('DELETE', path, allow404: true);
  }
}
