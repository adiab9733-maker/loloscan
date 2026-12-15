import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:loloscan/core/cloud/authed_http.dart';
import 'package:loloscan/core/cloud/cloud_store.dart';
import 'package:loloscan/core/cloud/dropbox_store.dart';
import 'package:loloscan/core/cloud/google_drive_store.dart';
import 'package:loloscan/core/cloud/onedrive_store.dart';
import 'package:path/path.dart' as p;

/// These run the stores against scripted HTTP servers that follow each
/// provider's documented protocol. They prove request shapes and recovery
/// logic; they are not a substitute for a live account test (see TESTING.md).
class Tokens implements TokenSource {
  int refreshes = 0;
  String current = 'old';
  @override
  Future<String> accessToken({bool refresh = false}) async {
    if (refresh) {
      refreshes++;
      current = 'new';
    }
    return current;
  }
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('oauth'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('expired token is refreshed once, then reported as expired', () async {
    final t = Tokens();
    var calls = 0;
    final h = AuthedHttp(t, client: MockClient((r) async {
      calls++;
      return http.Response('', r.headers['Authorization'] == 'Bearer new' ? 200 : 401);
    }));
    expect((await h.call('GET', Uri.parse('https://x/y'))).statusCode, 200);
    expect(t.refreshes, 1);
    expect(calls, 2, reason: 'one 401, one retry with the refreshed token');
    final dead = AuthedHttp(t, client: MockClient((_) async => http.Response('', 401)));
    await expectLater(dead.call('GET', Uri.parse('https://x')), throwsA(isA<CloudAuthExpired>()));
  });

  test('Google Drive: resumable upload resumes from the confirmed offset after a drop', () async {
    final big = File(p.join(tmp.path, 'b.bin'))
      ..writeAsBytesSync(Uint8List.fromList(List.generate(GoogleDriveStore.chunk * 2 + 10, (i) => i % 256)));
    final received = BytesBuilder();
    var dropped = false;
    final store = GoogleDriveStore(Tokens(), client: MockClient((r) async {
      final u = r.url;
      if (u.path == '/drive/v3/files' && r.method == 'GET') {
        final q = u.queryParameters['q']!;
        if (q.contains("name = 'LoloScan'")) return http.Response(jsonEncode({'files': [{'id': 'ROOT', 'name': 'LoloScan', 'mimeType': 'application/vnd.google-apps.folder'}]}), 200);
        return http.Response(jsonEncode({'files': []}), 200);
      }
      if (u.path == '/upload/drive/v3/files' && r.method == 'POST') {
        expect(jsonDecode(r.body)['parents'], ['ROOT']);
        expect(r.headers['X-Upload-Content-Length'], '${big.lengthSync()}');
        return http.Response('', 200, headers: {'location': 'https://www.googleapis.com/upload/session/1'});
      }
      if (u.path == '/upload/session/1') {
        final range = r.headers['Content-Range']!;
        if (range.startsWith('bytes */')) {
          return http.Response('', 308, headers: {'range': 'bytes=0-${received.length - 1}'});
        }
        final start = int.parse(range.split(' ')[1].split('-')[0]);
        expect(start, received.length, reason: 'never re-sends or skips bytes');
        if (start == GoogleDriveStore.chunk && !dropped) {
          dropped = true;
          throw const SocketException('connection reset');
        }
        received.add(r.bodyBytes);
        if (received.length == big.lengthSync()) return http.Response('{"id":"F"}', 200);
        return http.Response('', 308, headers: {'range': 'bytes=0-${received.length - 1}'});
      }
      return http.Response('unexpected ${r.method} $u', 500);
    }));
    await store.upload('big.bin', big);
    expect(dropped, isTrue);
    expect(received.toBytes(), big.readAsBytesSync());
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('Google Drive maps storageQuotaExceeded', () async {
    final store = GoogleDriveStore(Tokens(), client: MockClient((r) async {
      if (r.url.path.endsWith('/about')) return http.Response('{"error":{"errors":[{"reason":"storageQuotaExceeded"}]}}', 403);
      return http.Response('', 500);
    }));
    await expectLater(store.quota(), throwsA(isA<CloudQuotaExceeded>()));
  });

  test('Dropbox: ASCII-safe API args, not_found -> null, session upload with offset correction', () async {
    expect(DropboxStore.apiArg({'path': '/فاتورة.pdf'}), r'{"path":"/\u0641\u0627\u062a\u0648\u0631\u0629.pdf"}');
    final big = File(p.join(tmp.path, 'd.bin'))
      ..writeAsBytesSync(Uint8List.fromList(List.generate(DropboxStore.part * 3 + 5, (i) => i % 7)));
    final got = BytesBuilder();
    var corrected = false;
    final store = DropboxStore(Tokens(), client: MockClient((r) async {
      final arg = r.headers['Dropbox-API-Arg'];
      expect(arg == null || arg.codeUnits.every((c) => c < 128), isTrue);
      switch (r.url.path) {
        case '/2/files/download':
          return http.Response('{"error_summary":"path/not_found/"}', 409);
        case '/2/files/upload_session/start':
          got.add(r.bodyBytes);
          return http.Response('{"session_id":"S"}', 200);
        case '/2/files/upload_session/append_v2':
          final off = jsonDecode(arg!)['cursor']['offset'] as int;
          if (!corrected && off == DropboxStore.part * 2) {
            // Server only has 1 part + 100 bytes (e.g. the previous append was cut).
            corrected = true;
            final keep = got.takeBytes().sublist(0, DropboxStore.part * 2);
            got.add(keep);
            return http.Response(jsonEncode({'error': {'.tag': 'incorrect_offset', 'correct_offset': DropboxStore.part * 2}}), 409);
          }
          expect(off, got.length);
          got.add(r.bodyBytes);
          return http.Response('null', 200);
        case '/2/files/upload_session/finish':
          expect(jsonDecode(arg!)['cursor']['offset'], got.length);
          got.add(r.bodyBytes);
          return http.Response('{}', 200);
      }
      return http.Response('unexpected ${r.url}', 500);
    }));
    expect(await store.readBytes('missing.pdf'), isNull);
    await store.upload('big.bin', big);
    expect(got.toBytes(), big.readAsBytesSync());
  });

  test('OneDrive: app-folder paths and upload session fragments', () async {
    final big = File(p.join(tmp.path, 'o.bin'))
      ..writeAsBytesSync(Uint8List.fromList(List.generate(OneDriveStore.fragment + 1000, (i) => i % 13)));
    final got = BytesBuilder();
    final store = OneDriveStore(Tokens(), client: MockClient((r) async {
      if (r.url.path.endsWith('/createUploadSession')) {
        expect(r.url.path, contains('/special/approot:/Backups/%D9%86%D8%B3%D8%AE%D8%A9.bin:'));
        return http.Response(jsonEncode({'uploadUrl': 'https://up.example/session'}), 200);
      }
      return http.Response('unexpected', 500);
    }));
    // The session URL is called without the bearer token by design.
    final server = await HttpServer.bind('127.0.0.1', 0);
    server.listen((req) async {
      final range = req.headers.value('content-range')!;
      final bytes = await req.fold<BytesBuilder>(BytesBuilder(), (b, c) => b..add(c));
      expect(int.parse(range.split(' ')[1].split('-')[0]), got.length);
      got.add(bytes.toBytes());
      req.response.statusCode = got.length == big.lengthSync() ? 201 : 202;
      req.response.write(got.length == big.lengthSync() ? '{}' : jsonEncode({'nextExpectedRanges': ['${got.length}-']}));
      await req.response.close();
    });
    final local = OneDriveStore(Tokens(), client: MockClient((r) async {
      if (r.url.path.endsWith('/createUploadSession')) {
        expect(r.url.path, contains('/special/approot:/Backups/%D9%86%D8%B3%D8%AE%D8%A9.bin:'));
        return http.Response(jsonEncode({'uploadUrl': 'http://127.0.0.1:${server.port}/s'}), 200);
      }
      return http.Response('unexpected', 500);
    }));
    expect(store.provider, CloudProvider.oneDrive);
    await local.upload('Backups/نسخة.bin', big);
    await server.close(force: true);
    expect(got.toBytes(), big.readAsBytesSync());
  });
}
