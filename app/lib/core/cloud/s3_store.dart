import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import 'cloud_store.dart';

/// Amazon S3 and S3-compatible services (Cloudflare R2, Backblaze B2,
/// Wasabi, MinIO, …) with AWS Signature Version 4 and path-style URLs.
/// Large files use multipart upload (8 MiB parts); a failed part is retried
/// without re-sending the parts already stored.
class S3Store extends CloudStore {
  S3Store({
    required this.endpoint,
    required this.region,
    required this.bucket,
    required this.accessKey,
    required this.secretKey,
    this.root = 'LoloScan',
    http.Client? client,
    DateTime Function()? clock,
  })  : _http = client ?? http.Client(),
        _now = clock ?? DateTime.now {
    final u = Uri.parse(endpoint);
    final local = u.host == 'localhost' || u.host == '127.0.0.1';
    if (u.scheme != 'https' && !local) throw ArgumentError('S3 requires https');
  }

  final String endpoint;
  final String region;
  final String bucket;
  final String accessKey;
  final String secretKey;
  final String root;
  final http.Client _http;
  final DateTime Function() _now;
  static const partSize = 8 * 1024 * 1024;

  @override
  CloudProvider get provider => CloudProvider.s3;

  String _key(String path) => [...root.split('/'), ...path.split('/')].where((s) => s.isNotEmpty).join('/');

  static String _enc(String s, {bool slash = true}) {
    final b = StringBuffer();
    for (final c in utf8.encode(s)) {
      final ch = String.fromCharCode(c);
      if (RegExp(r'[A-Za-z0-9\-._~]').hasMatch(ch) || (!slash && ch == '/')) {
        b.write(ch);
      } else {
        b.write('%${c.toRadixString(16).toUpperCase().padLeft(2, '0')}');
      }
    }
    return b.toString();
  }

  Uri _uri(String key, [Map<String, String> q = const {}]) {
    final e = endpoint.endsWith('/') ? endpoint.substring(0, endpoint.length - 1) : endpoint;
    final query = (q.keys.toList()..sort()).map((k) => '${_enc(k)}=${_enc(q[k]!)}').join('&');
    return Uri.parse('$e/${_enc(bucket)}/${_enc(key, slash: false)}${query.isEmpty ? '' : '?$query'}');
  }

  /// SigV4 headers for a request. Public for the AWS test-vector test.
  Map<String, String> sign(String method, Uri uri, Map<String, String> headers, String payloadHash) {
    final t = _now().toUtc();
    String two(int v) => v.toString().padLeft(2, '0');
    final date = '${t.year}${two(t.month)}${two(t.day)}';
    final amz = '${date}T${two(t.hour)}${two(t.minute)}${two(t.second)}Z';
    final h = <String, String>{
      ...headers.map((k, v) => MapEntry(k.toLowerCase(), v.trim())),
      'host': uri.hasPort && !(uri.port == 443 || uri.port == 80) ? '${uri.host}:${uri.port}' : uri.host,
      'x-amz-date': amz,
      'x-amz-content-sha256': payloadHash,
    };
    final names = h.keys.toList()..sort();
    final canonicalQuery = uri.query.isEmpty
        ? ''
        : (uri.query.split('&').map((kv) {
            final i = kv.indexOf('=');
            final k = Uri.decodeQueryComponent(i < 0 ? kv : kv.substring(0, i));
            final v = i < 0 ? '' : Uri.decodeQueryComponent(kv.substring(i + 1));
            return '${_enc(k)}=${_enc(v)}';
          }).toList()
              ..sort())
            .join('&');
    final canonical = [
      method,
      uri.path.isEmpty ? '/' : uri.path,
      canonicalQuery,
      ...names.map((n) => '$n:${h[n]}'),
      '',
      names.join(';'),
      payloadHash,
    ].join('\n');
    final scope = '$date/$region/s3/aws4_request';
    final toSign = ['AWS4-HMAC-SHA256', amz, scope, sha256.convert(utf8.encode(canonical)).toString()].join('\n');
    List<int> hmac(List<int> k, String m) => Hmac(sha256, k).convert(utf8.encode(m)).bytes;
    final kSigning = hmac(hmac(hmac(hmac(utf8.encode('AWS4$secretKey'), date), region), 's3'), 'aws4_request');
    final sig = Hmac(sha256, kSigning).convert(utf8.encode(toSign)).toString();
    return {
      ...h..remove('host'),
      'Authorization': 'AWS4-HMAC-SHA256 Credential=$accessKey/$scope, SignedHeaders=${names.join(';')}, Signature=$sig',
    };
  }

  Future<http.Response> _req(String method, String key,
      {Map<String, String> q = const {}, List<int>? body, Map<String, String> headers = const {}, bool allow404 = false}) async {
    final uri = _uri(key, q);
    final payload = body ?? const <int>[];
    final hash = sha256.convert(payload).toString();
    final req = http.Request(method, uri)..headers.addAll(sign(method, uri, headers, hash));
    if (body != null) req.bodyBytes = body;
    final res = await http.Response.fromStream(await _http.send(req));
    final s = res.statusCode;
    if (s == 404 && allow404) return res;
    if (s == 403 && res.body.contains('SignatureDoesNotMatch')) throw CloudError(s, res.body);
    if (s == 401 || s == 403) throw CloudAuthExpired('S3 $s ${res.body}');
    if (s == 404) throw CloudNotFound(key);
    if (s >= 400) {
      if (res.body.contains('QuotaExceeded') || res.body.contains('EntityTooLarge')) throw const CloudQuotaExceeded();
      throw CloudError(s, res.body);
    }
    return res;
  }

  @override
  Future<CloudQuota?> quota() async => null; // S3 has no per-account quota API

  @override
  Future<List<CloudEntry>> list(String folder) async {
    final prefix = _key(folder).isEmpty ? '' : '${_key(folder)}/';
    final out = <CloudEntry>[];
    String? token;
    do {
      final res = await _req('GET', '', q: {
        'list-type': '2',
        'prefix': prefix,
        'delimiter': '/',
        'continuation-token': ?token,
      });
      final doc = XmlDocument.parse(utf8.decode(res.bodyBytes));
      for (final c in doc.findAllElements('Contents')) {
        final key = c.getElement('Key')!.innerText;
        if (key == prefix) continue; // folder marker
        out.add(CloudEntry(
          path: joinPath(folder, key.substring(prefix.length)),
          isFolder: false,
          size: int.tryParse(c.getElement('Size')?.innerText ?? ''),
          modified: DateTime.tryParse(c.getElement('LastModified')?.innerText ?? ''),
          etag: c.getElement('ETag')?.innerText,
        ));
      }
      for (final c in doc.findAllElements('CommonPrefixes')) {
        final key = c.getElement('Prefix')!.innerText;
        out.add(CloudEntry(path: joinPath(folder, key.substring(prefix.length).replaceAll(RegExp(r'/$'), '')), isFolder: true));
      }
      token = doc.findAllElements('IsTruncated').firstOrNull?.innerText == 'true'
          ? doc.findAllElements('NextContinuationToken').firstOrNull?.innerText
          : null;
    } while (token != null);
    return out;
  }

  @override
  Future<CloudEntry?> stat(String path) async {
    final res = await _req('HEAD', _key(path), allow404: true);
    if (res.statusCode == 200) {
      return CloudEntry(
          path: path, isFolder: false, size: int.tryParse(res.headers['content-length'] ?? ''), etag: res.headers['etag']);
    }
    // Folders are prefixes; one exists if anything lives under it.
    final l = await _req('GET', '', q: {'list-type': '2', 'prefix': '${_key(path)}/', 'max-keys': '1'});
    return l.body.contains('<Key>') ? CloudEntry(path: path, isFolder: true) : null;
  }

  @override
  Future<void> createFolder(String path) => _req('PUT', '${_key(path)}/', body: const []);

  @override
  Future<void> ensureFolders(String path) async {} // prefixes need no creation

  @override
  Future<void> upload(String path, File file, {Progress? onProgress}) async {
    final total = await file.length();
    if (total <= partSize) {
      await _req('PUT', _key(path), body: await file.readAsBytes());
      onProgress?.call(total, total);
      return;
    }
    final key = _key(path);
    final init = await _req('POST', key, q: {'uploads': ''}, body: const []);
    final uploadId = XmlDocument.parse(init.body).findAllElements('UploadId').first.innerText;
    final etags = <String>[];
    final raf = await file.open();
    try {
      var part = 1;
      for (var pos = 0; pos < total; pos += partSize, part++) {
        final bytes = await raf.read(partSize);
        http.Response? res;
        for (var attempt = 0; attempt < 3 && res == null; attempt++) {
          try {
            res = await _req('PUT', key, q: {'partNumber': '$part', 'uploadId': uploadId}, body: bytes);
          } on CloudError catch (e) {
            if (!e.retryable || attempt == 2) rethrow;
          }
        }
        etags.add(res!.headers['etag']!);
        onProgress?.call(pos + bytes.length, total);
      }
      final xml = StringBuffer('<CompleteMultipartUpload>');
      for (var i = 0; i < etags.length; i++) {
        xml.write('<Part><PartNumber>${i + 1}</PartNumber><ETag>${etags[i]}</ETag></Part>');
      }
      xml.write('</CompleteMultipartUpload>');
      await _req('POST', key, q: {'uploadId': uploadId}, body: utf8.encode(xml.toString()));
    } catch (_) {
      await _req('DELETE', key, q: {'uploadId': uploadId}, allow404: true).catchError((_) => http.Response('', 0));
      rethrow;
    } finally {
      await raf.close();
    }
  }

  @override
  Future<void> uploadBytes(String path, Uint8List bytes) => _req('PUT', _key(path), body: bytes);

  @override
  Future<void> download(String path, File dest, {Progress? onProgress}) async {
    final b = await _req('GET', _key(path));
    await File('${dest.path}.part').writeAsBytes(b.bodyBytes, flush: true);
    await File('${dest.path}.part').rename(dest.path);
    onProgress?.call(b.bodyBytes.length, b.bodyBytes.length);
  }

  @override
  Future<Uint8List?> readBytes(String path) async {
    final r = await _req('GET', _key(path), allow404: true);
    return r.statusCode == 404 ? null : r.bodyBytes;
  }

  @override
  Future<void> delete(String path) => _req('DELETE', _key(path), allow404: true);
}
