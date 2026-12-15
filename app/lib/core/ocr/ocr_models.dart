import '../vision/geometry.dart';

/// A recognised line of text with its box in normalized page coordinates
/// (origin top-left, 0..1).
class OcrLine {
  const OcrLine({
    required this.text,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    this.confidence,
    this.language,
  });

  final String text;
  final double left;
  final double top;
  final double width;
  final double height;

  /// 0..1 when the engine reports it; null otherwise (ML Kit on iOS).
  final double? confidence;

  /// BCP-47 tag when known, e.g. `ar`, `en`.
  final String? language;

  bool get isRtl => _rtl.hasMatch(text);
  static final _rtl = RegExp(r'[֐-ࣿיִ-﷿ﹰ-﻿]');

  Map<String, dynamic> toJson() => {
        'text': text,
        'box': [left, top, width, height],
        if (confidence != null) 'confidence': confidence,
        if (language != null) 'language': language,
      };

  factory OcrLine.fromJson(Map<String, dynamic> j) {
    final b = (j['box'] as List).cast<num>();
    return OcrLine(
      text: j['text'] as String,
      left: b[0].toDouble(),
      top: b[1].toDouble(),
      width: b[2].toDouble(),
      height: b[3].toDouble(),
      confidence: (j['confidence'] as num?)?.toDouble(),
      language: j['language'] as String?,
    );
  }
}

/// A paragraph-level block: lines that belong together in reading order.
class OcrBlock {
  const OcrBlock(this.lines);
  final List<OcrLine> lines;

  String get text => lines.map((l) => l.text).join('\n');

  Map<String, dynamic> toJson() => {'lines': lines.map((l) => l.toJson()).toList()};
  factory OcrBlock.fromJson(Map<String, dynamic> j) =>
      OcrBlock((j['lines'] as List).map((e) => OcrLine.fromJson(e as Map<String, dynamic>)).toList());
}

class OcrPageResult {
  const OcrPageResult({required this.blocks, required this.engine, this.languages = const []});

  final List<OcrBlock> blocks;
  final String engine;
  final List<String> languages;

  Iterable<OcrLine> get lines => blocks.expand((b) => b.lines);

  String get text => blocks.map((b) => b.text).join('\n\n');

  /// Mean confidence over lines that report one.
  double? get meanConfidence {
    final c = lines.map((l) => l.confidence).whereType<double>().toList();
    if (c.isEmpty) return null;
    return c.reduce((a, b) => a + b) / c.length;
  }

  /// Lines with confidence below [threshold], for the correction UI.
  List<OcrLine> uncertainLines([double threshold = 0.6]) =>
      lines.where((l) => (l.confidence ?? 1) < threshold).toList();

  Map<String, dynamic> toJson() => {
        'engine': engine,
        'languages': languages,
        'blocks': blocks.map((b) => b.toJson()).toList(),
      };

  factory OcrPageResult.fromJson(Map<String, dynamic> j) => OcrPageResult(
        engine: j['engine'] as String? ?? 'unknown',
        languages: (j['languages'] as List?)?.cast<String>() ?? const [],
        blocks: (j['blocks'] as List).map((e) => OcrBlock.fromJson(e as Map<String, dynamic>)).toList(),
      );

  /// Orders blocks for reading: top-to-bottom, then by column. Columns flow
  /// right-to-left when the page is predominantly Arabic/Hebrew.
  OcrPageResult sortedForReading() {
    final rtl = lines.where((l) => l.isRtl).length > lines.length / 2;
    Pt key(OcrBlock b) {
      final l = b.lines.first;
      return Pt(rtl ? 1 - (l.left + l.width) : l.left, l.top);
    }

    final sorted = [...blocks]..sort((a, b) {
        final ka = key(a), kb = key(b);
        // Same "row band" -> sort by column; otherwise by vertical position.
        if ((ka.y - kb.y).abs() < 0.02) return ka.x.compareTo(kb.x);
        return ka.y.compareTo(kb.y);
      });
    return OcrPageResult(blocks: sorted, engine: engine, languages: languages);
  }
}

/// Engine-agnostic OCR interface.
abstract interface class OcrEngine {
  String get id;

  /// Languages this engine can read on this device right now.
  Future<List<String>> availableLanguages();

  Future<OcrPageResult> recognize(String imagePath, {List<String> languages});
}
