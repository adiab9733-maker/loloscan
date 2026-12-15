import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tesseract_ocr/android_ios.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../settings/settings_controller.dart';

/// One downloadable Tesseract language model (tessdata_fast, Apache-2.0).
class OcrModel {
  const OcrModel(this.lang, this.code, this.bytes, this.sha256, {this.bundled = false});

  /// App language code (ar, en, fr…) and Tesseract code (ara, eng, fra…).
  final String lang;
  final String code;
  final int bytes;
  final String sha256;

  /// Shipped inside the APK: always available offline, cannot be removed.
  final bool bundled;

  Uri get url => Uri.parse('https://raw.githubusercontent.com/tesseract-ocr/tessdata_fast/main/$code.traineddata');
}

/// Arabic and English are bundled. Everything else is downloaded only when the
/// user asks, verified against the pinned SHA-256 below, and then works
/// offline. Sizes and hashes were read from the published files.
const ocrModelCatalog = <OcrModel>[
  OcrModel('ar', 'ara', 1432056, 'e3206d3dc87fd50c24a0fb9f01838615911d25168f4e64415244b67d2bb3e729', bundled: true),
  OcrModel('en', 'eng', 4113088, '7d4322bd2a7749724879683fc3912cb542f19906c83bcc1a52132556427170b2', bundled: true),
  OcrModel('fr', 'fra', 1130365, 'ced037562e8c80c13122dece28dd477d399af80911a28791a66a63ac1e3445ca'),
  OcrModel('de', 'deu', 1525436, '19d219bbb6672c869d20a9636c6816a81eb9a71796cb93ebe0cb1530e2cdb22d'),
  OcrModel('es', 'spa', 2294433, '6f2e04d02774a18f01bed44b1111f2cd7f3ba7ac9dc4373cd3f898a40ea6b464'),
  OcrModel('it', 'ita', 2701314, 'b8f89e1e785118dac4d51ae042c029a64edb5c3ee42ef73027a6d412748d8827'),
  OcrModel('pt', 'por', 1982756, 'c4932b937207a9514b7514d518b931a99938c02a28a5a5a553f8599ed58b7deb'),
  OcrModel('tr', 'tur', 4550554, '7393381111e1152420fc4092cb44eef4237580d21b92bf30d7d221aad192c6b7'),
  OcrModel('fa', 'fas', 431500, 'db1c0a91208aff00d3cf1ed2c1d23f76419afd5f024688b4f71adc3f2ce4a505'),
  OcrModel('ur', 'urd', 1398718, '62e8250ce2a994106e313a82e26a516a39e2cf159d0ce3c5b5008387fd0d555f'),
  OcrModel('ru', 'rus', 3861738, 'e16e5e036cce1d9ec2b00063cf8b54472625b9e14d893a169e2b0dedeb4df225'),
  OcrModel('hi', 'hin', 1122751, '4c73ffc59d497c186b19d1e90f5d721d678ea6b2e277b719bee4e2af12271825'),
];

OcrModel? ocrModelFor(String lang) => ocrModelCatalog.where((m) => m.lang == lang).firstOrNull;

class OcrModelIntegrityError implements Exception {
  const OcrModelIntegrityError(this.code);
  final String code;
  @override
  String toString() => 'Downloaded $code model failed its integrity check and was discarded.';
}

/// Downloads, verifies, lists and removes optional OCR language models.
class OcrModelManager {
  OcrModelManager({required this.tessdataDir, http.Client? client}) : _client = client ?? http.Client();

  /// The `tessdata` folder Tesseract reads from.
  final Future<Directory> Function() tessdataDir;
  final http.Client _client;

  Future<File> _file(OcrModel m) async => File(p.join((await tessdataDir()).path, '${m.code}.traineddata'));

  Future<bool> isInstalled(OcrModel m) async => m.bundled || (await _file(m)).existsSync();

  Future<Set<String>> installedLanguages() async {
    final out = <String>{};
    for (final m in ocrModelCatalog) {
      if (await isInstalled(m)) out.add(m.lang);
    }
    return out;
  }

  /// Bytes used by downloaded (not bundled) models.
  Future<int> downloadedBytes() async {
    var n = 0;
    for (final m in ocrModelCatalog.where((m) => !m.bundled)) {
      final f = await _file(m);
      if (f.existsSync()) n += f.lengthSync();
    }
    return n;
  }

  /// Streams the model to a `.part` file, reporting progress 0..1, checks
  /// size and SHA-256, then moves it into place. A cancelled or corrupted
  /// download never leaves a usable-looking file behind.
  Future<void> download(OcrModel m, {void Function(double)? onProgress, bool Function()? cancelled}) async {
    if (m.bundled) return;
    final dest = await _file(m);
    dest.parent.createSync(recursive: true);
    final part = File('${dest.path}.part');
    final res = await _client.send(http.Request('GET', m.url));
    if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}', uri: m.url);
    final total = res.contentLength ?? m.bytes;
    final sink = part.openWrite();
    final digest = AccumulatorSink<Digest>();
    final hasher = sha256.startChunkedConversion(digest);
    var got = 0;
    try {
      await for (final chunk in res.stream) {
        if (cancelled?.call() == true) throw const _Cancelled();
        sink.add(chunk);
        hasher.add(chunk);
        got += chunk.length;
        onProgress?.call(total == 0 ? 0 : (got / total).clamp(0, 1).toDouble());
      }
      await sink.close();
      hasher.close();
      if (got != m.bytes || digest.events.single.toString() != m.sha256) throw OcrModelIntegrityError(m.code);
      await part.rename(dest.path);
    } catch (e) {
      try {
        await sink.close();
      } catch (_) {}
      if (part.existsSync()) part.deleteSync();
      if (e is _Cancelled) return;
      rethrow;
    }
  }

  Future<void> remove(OcrModel m) async {
    if (m.bundled) return;
    final f = await _file(m);
    if (f.existsSync()) f.deleteSync();
  }
}

class _Cancelled implements Exception {
  const _Cancelled();
}

/// Minimal sink to collect the final digest of a chunked hash.
class AccumulatorSink<T> implements Sink<T> {
  final events = <T>[];
  @override
  void add(T event) => events.add(event);
  @override
  void close() {}
}

final ocrModelManagerProvider = Provider<OcrModelManager>(
  (ref) => OcrModelManager(tessdataDir: () async => Directory(await FlutterTesseractOcr.getTessdataPath())),
);

/// Languages the user wants recognised (default Arabic + English).
class OcrLanguages extends Notifier<List<String>> {
  @override
  List<String> build() => ref.watch(sharedPrefsProvider).getStringList('ocr.languages') ?? const ['ar', 'en'];

  Future<void> set(List<String> langs) async {
    final v = langs.isEmpty ? const ['ar', 'en'] : langs;
    await ref.read(sharedPrefsProvider).setStringList('ocr.languages', v);
    state = v;
  }
}

final ocrLanguagesProvider = NotifierProvider<OcrLanguages, List<String>>(OcrLanguages.new);
