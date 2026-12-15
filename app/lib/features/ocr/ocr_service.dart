import 'dart:io';
import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tesseract_ocr/android_ios.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;

import '../../core/ocr/hocr_parser.dart';
import '../../core/ocr/ocr_models.dart';
import 'ocr_model_manager.dart';

/// Tesseract (Apache-2.0) with bundled `ara` + `eng` fast models. Handles
/// Arabic, English and mixed pages fully offline. More languages are
/// downloaded on demand by [OcrModelManager] (Settings → OCR languages).
class TesseractEngine implements OcrEngine {
  @override
  String get id => 'tesseract';

  @override
  Future<List<String>> availableLanguages() async => const ['ar', 'en'];

  static String _code(String lang) => ocrModelFor(lang)?.code ?? lang;

  @override
  Future<OcrPageResult> recognize(String imagePath, {List<String> languages = const ['ar', 'en']}) async {
    final lang = languages.map(_code).join('+');
    final hocr = await FlutterTesseractOcr.extractHocr(imagePath, language: lang, args: {
      'preserve_interword_spaces': '1',
      'psm': '3', // automatic page segmentation: columns, paragraphs.
    });
    return HocrParser.parse(hocr, engine: id, languages: languages);
  }
}

/// Google ML Kit on-device recogniser: fast, very accurate for Latin script,
/// but it has no Arabic model, so it is used for Latin-only pages. Uses the
/// Play services model; when that is unavailable (no Play services, model not
/// downloaded yet) [OcrService] falls back to offline Tesseract.
class MlKitLatinEngine implements OcrEngine {
  @override
  String get id => 'mlkit-latin';

  @override
  Future<List<String>> availableLanguages() async => const ['en', 'fr', 'de', 'es', 'it', 'pt', 'tr', 'id', 'nl'];

  @override
  Future<OcrPageResult> recognize(String imagePath, {List<String> languages = const ['en']}) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final res = await recognizer.processImage(InputImage.fromFilePath(imagePath));
      final bytes = await File(imagePath).readAsBytes();
      final info = img.findDecoderForData(bytes)?.startDecode(bytes);
      final w = (info?.width ?? 1).toDouble(), h = (info?.height ?? 1).toDouble();
      OcrLine line(TextLine l) {
        final Rect b = l.boundingBox;
        return OcrLine(
          text: l.text,
          left: b.left / w,
          top: b.top / h,
          width: b.width / w,
          height: b.height / h,
          confidence: l.confidence,
          language: l.recognizedLanguages.isEmpty ? null : l.recognizedLanguages.first,
        );
      }

      return OcrPageResult(
        engine: id,
        languages: languages,
        blocks: [for (final b in res.blocks) OcrBlock([for (final l in b.lines) line(l)])],
      ).sortedForReading();
    } finally {
      await recognizer.close();
    }
  }
}

/// Picks an engine per request. Arabic (or unknown) -> Tesseract ara+eng,
/// which also reads mixed Arabic/English lines. Latin-only -> ML Kit.
class OcrService {
  OcrService({OcrEngine? arabic, OcrEngine? latin})
      : _arabic = arabic ?? TesseractEngine(),
        _latin = latin ?? MlKitLatinEngine();
  final OcrEngine _arabic;
  final OcrEngine _latin;

  Future<OcrPageResult> recognize(String imagePath, {List<String> languages = const ['ar', 'en']}) async {
    final latinOnly = languages.isNotEmpty && languages.every(_mlKitLatin.contains);
    if (latinOnly) {
      try {
        return await _latin.recognize(imagePath, languages: languages);
      } catch (_) {
        // ML Kit unavailable: same page, offline Tesseract instead.
      }
    }
    return _arabic.recognize(imagePath, languages: languages);
  }

  static const _mlKitLatin = {'en', 'fr', 'de', 'es', 'it', 'pt', 'tr', 'id', 'nl'};
}

final ocrServiceProvider = Provider<OcrService>((ref) => OcrService());
