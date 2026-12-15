import 'package:flutter_test/flutter_test.dart';
import 'package:loloscan/core/ocr/hocr_parser.dart';

const sample = '''
<div class='ocr_page' id='page_1' title='image "x.png"; bbox 0 0 1000 2000; ppageno 0'>
 <div class='ocr_carea' id='block_1_1' title="bbox 100 100 900 300">
  <p class='ocr_par' id='par_1_1' lang='ara' title="bbox 100 100 900 300">
   <span class='ocr_line' id='line_1_1' title="bbox 500 100 900 140; baseline 0 -5; x_size 40">
    <span class='ocrx_word' id='word_1_1' title='bbox 700 100 900 140; x_wconf 91'>فاتورة</span>
    <span class='ocrx_word' id='word_1_2' title='bbox 500 100 690 140; x_wconf 85'>ضريبية</span>
   </span>
   <span class='ocr_line' id='line_1_2' title="bbox 100 200 600 240; baseline 0 -5; x_size 40">
    <span class='ocrx_word' id='word_1_3' title='bbox 100 200 300 240; x_wconf 40'>Total</span>
    <span class='ocrx_word' id='word_1_4' title='bbox 320 200 600 240; x_wconf 60'>&amp; VAT</span>
   </span>
  </p>
 </div>
</div>''';

void main() {
  test('parses lines, boxes and confidence from hOCR', () {
    final r = HocrParser.parse(sample);
    final lines = r.lines.toList();
    expect(lines.map((l) => l.text), ['فاتورة ضريبية', 'Total & VAT']);
    expect(lines[0].left, closeTo(0.5, 1e-9));
    expect(lines[0].top, closeTo(0.05, 1e-9));
    expect(lines[0].confidence, closeTo(0.88, 1e-9));
    expect(lines[0].isRtl, isTrue);
    expect(r.uncertainLines().single.text, 'Total & VAT');
  });
}
