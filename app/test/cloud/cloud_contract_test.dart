import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:loloscan/core/cloud/cloud_store.dart';
import 'package:loloscan/core/cloud/s3_store.dart';
import 'package:loloscan/core/cloud/webdav_store.dart';
import 'package:path/path.dart' as p;

/// Runs the same contract against real servers started by
/// tools/test/cloud_servers.sh. Skipped (and reported as skipped) when the
/// servers aren't running, never faked.
void contract(String name, CloudStore Function() make, {required bool hasQuota}) {
  group(name, () {
    late CloudStore s;
    late Directory tmp;
    setUp(() {
      s = make();
      tmp = Directory.systemTemp.createTempSync('cloud');
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    test('folders, small and large files, Arabic names, stat, list, delete', () async {
      final base = 'run_${DateTime.now().microsecondsSinceEpoch}';
      await s.ensureFolders('$base/مستندات/2026');
      await s.uploadBytes('$base/مستندات/2026/فاتورة.json', Uint8List.fromList('{"a":1}'.codeUnits));
      expect(String.fromCharCodes((await s.readBytes('$base/مستندات/2026/فاتورة.json'))!), '{"a":1}');
      expect(await s.readBytes('$base/missing.bin'), isNull);
      expect(await s.stat('$base/missing.bin'), isNull);

      // 17 MiB: multipart on S3, streamed PUT on WebDAV.
      final big = File(p.join(tmp.path, 'big.bin'))
        ..writeAsBytesSync(Uint8List.fromList(List.generate(17 * 1024 * 1024, (i) => (i * 31) % 256)));
      var last = 0;
      await s.upload('$base/big.bin', big, onProgress: (sent, _) => last = sent);
      expect(last, big.lengthSync());
      expect((await s.stat('$base/big.bin'))!.size, big.lengthSync());
      final back = File(p.join(tmp.path, 'back.bin'));
      await s.download('$base/big.bin', back);
      expect(back.readAsBytesSync(), big.readAsBytesSync());

      final names = (await s.list(base)).map((e) => '${e.name}${e.isFolder ? '/' : ''}').toSet();
      expect(names, {'مستندات/', 'big.bin'});
      expect((await s.list('$base/مستندات/2026')).single.name, 'فاتورة.json');

      await s.delete('$base/big.bin');
      expect(await s.stat('$base/big.bin'), isNull);
      if (hasQuota) expect(await s.quota(), isNotNull);
    }, timeout: const Timeout(Duration(minutes: 2)));
  });
}

void main() {
  final dav = Platform.environment['LOLOSCAN_TEST_WEBDAV_URL'];
  final s3 = Platform.environment['LOLOSCAN_TEST_S3_URL'];

  if (dav == null) {
    test('WebDAV contract', () {}, skip: 'start tools/test/cloud_servers.sh');
  } else {
    contract('WebDAV', () => WebDavStore(baseUrl: dav, username: 'tester', password: 'secret-app-password'),
        hasQuota: false);
    test('WebDAV wrong password reports expired auth', () async {
      final bad = WebDavStore(baseUrl: dav, username: 'tester', password: 'nope');
      await expectLater(bad.list(''), throwsA(isA<CloudAuthExpired>()));
    });
  }

  if (s3 == null) {
    test('S3 contract', () {}, skip: 'start tools/test/cloud_servers.sh');
  } else {
    setUpAll(() async {
      // moto accepts any credentials; create the bucket once.
      final st = S3Store(endpoint: s3, region: 'us-east-1', bucket: 'loloscan-test', accessKey: 'AKIDTEST', secretKey: 'x');
      final uri = Uri.parse('$s3/loloscan-test');
      final req = http.Request('PUT', uri)
        ..headers.addAll(st.sign('PUT', uri, const {}, 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855'));
      await http.Client().send(req);
    });
    contract(
        'S3',
        () => S3Store(endpoint: s3, region: 'us-east-1', bucket: 'loloscan-test', accessKey: 'AKIDTEST', secretKey: 'x'),
        hasQuota: false);
  }

  test('SigV4 matches the AWS documentation example (GET object, Range header)', () {
    // https://docs.aws.amazon.com/AmazonS3/latest/API/sig-v4-header-based-auth.html
    final st = S3Store(
      endpoint: 'https://examplebucket.s3.amazonaws.com',
      region: 'us-east-1',
      bucket: 'examplebucket',
      accessKey: 'AKIAIOSFODNN7EXAMPLE',
      secretKey: 'wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY',
      clock: () => DateTime.utc(2013, 5, 24),
    );
    final h = st.sign('GET', Uri.parse('https://examplebucket.s3.amazonaws.com/test.txt'), {'Range': 'bytes=0-9'},
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
    expect(h['Authorization'],
        'AWS4-HMAC-SHA256 Credential=AKIAIOSFODNN7EXAMPLE/20130524/us-east-1/s3/aws4_request, '
        'SignedHeaders=host;range;x-amz-content-sha256;x-amz-date, '
        'Signature=f0e8bdb87c964420e857bd35b5d6ed310bd44f0170aba48dd91039c6036bdb41');
  });
}
