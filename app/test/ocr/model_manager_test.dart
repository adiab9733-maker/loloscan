import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:loloscan/features/ocr/ocr_model_manager.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('tess'));
  tearDown(() => dir.deleteSync(recursive: true));

  OcrModelManager mgr(Uint8List body) => OcrModelManager(
        tessdataDir: () async => dir,
        client: MockClient.streaming((req, _) async {
          final chunks = [for (var i = 0; i < body.length; i += 1000) body.sublist(i, (i + 1000).clamp(0, body.length))];
          return http.StreamedResponse(Stream.fromIterable(chunks), 200, contentLength: body.length);
        }),
      );

  final good = Uint8List.fromList(List.generate(5000, (i) => i % 251));
  final model = OcrModel('xx', 'xxx', good.length, sha256.convert(good).toString());

  test('verified download is installed and can be removed', () async {
    final m = mgr(good);
    final progress = <double>[];
    await m.download(model, onProgress: progress.add);
    expect(File(p.join(dir.path, 'xxx.traineddata')).readAsBytesSync(), good);
    expect(progress.last, 1.0);
    expect(await m.isInstalled(model), isTrue);
    await m.remove(model);
    expect(await m.isInstalled(model), isFalse);
  });

  test('corrupted download is rejected and leaves nothing behind', () async {
    final bad = Uint8List.fromList(good)..[10] ^= 1;
    await expectLater(mgr(bad).download(model), throwsA(isA<OcrModelIntegrityError>()));
    expect(dir.listSync(), isEmpty);
  });

  test('cancelled download leaves nothing behind', () async {
    await mgr(good).download(model, cancelled: () => true);
    expect(dir.listSync(), isEmpty);
  });

  test('bundled Arabic and English are always installed', () async {
    final installed = await mgr(good).installedLanguages();
    expect(installed, containsAll(['ar', 'en']));
    expect(installed.contains('fr'), isFalse);
  });

  test('bundled model hashes match the shipped assets', () {
    for (final m in ocrModelCatalog.where((m) => m.bundled)) {
      final f = File('assets/tessdata/${m.code}.traineddata');
      expect(f.lengthSync(), m.bytes, reason: m.code);
      expect(sha256.convert(f.readAsBytesSync()).toString(), m.sha256, reason: m.code);
    }
  });
}
