import 'ocr_models.dart';

/// Parses Tesseract hOCR into [OcrPageResult] with normalized line boxes and
/// per-line confidence (mean of word `x_wconf`).
abstract final class HocrParser {
  static final _page = RegExp(r"class=.ocr_page.[^>]*?bbox (\d+) (\d+) (\d+) (\d+)");
  static final _par = RegExp(r"<p class=.ocr_par.(.*?)</p>", dotAll: true);
  static final _line = RegExp(
      r"<span class=.ocr_(?:line|caption|header|textfloat).[^>]*title=.bbox (\d+) (\d+) (\d+) (\d+)[^>]*>(.*?)</span>\s*(?=<span class=.ocr_(?:line|caption|header|textfloat)|</p>|$)",
      dotAll: true);
  static final _word = RegExp(r"<span class=.ocrx_word.[^>]*?x_wconf (\d+)[^>]*>(.*?)</span>", dotAll: true);
  static final _tags = RegExp('<[^>]+>');

  static OcrPageResult parse(String hocr, {String engine = 'tesseract', List<String> languages = const []}) {
    final pm = _page.firstMatch(hocr);
    final pw = pm == null ? 1.0 : double.parse(pm[3]!);
    final ph = pm == null ? 1.0 : double.parse(pm[4]!);
    final blocks = <OcrBlock>[];
    final pars = _par.allMatches(hocr).map((m) => m[1]!).toList();
    for (final par in pars.isEmpty ? [hocr] : pars) {
      final lines = <OcrLine>[];
      for (final lm in _line.allMatches(par)) {
        final words = _word.allMatches(lm[5]!).toList();
        final text = words.map((w) => _unescape(w[2]!.replaceAll(_tags, ''))).where((s) => s.trim().isNotEmpty).join(' ');
        if (text.trim().isEmpty) continue;
        final conf = words.isEmpty ? null : words.map((w) => int.parse(w[1]!)).reduce((a, b) => a + b) / words.length / 100;
        final x0 = double.parse(lm[1]!), y0 = double.parse(lm[2]!), x1 = double.parse(lm[3]!), y1 = double.parse(lm[4]!);
        lines.add(OcrLine(
          text: text,
          left: x0 / pw,
          top: y0 / ph,
          width: (x1 - x0) / pw,
          height: (y1 - y0) / ph,
          confidence: conf,
        ));
      }
      if (lines.isNotEmpty) blocks.add(OcrBlock(lines));
    }
    return OcrPageResult(blocks: blocks, engine: engine, languages: languages).sortedForReading();
  }

  static String _unescape(String s) => s
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');
}
