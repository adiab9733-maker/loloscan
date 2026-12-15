import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:loloscan/core/ocr/ocr_models.dart';
import 'package:loloscan/core/pdf/page_layout.dart';
import 'package:loloscan/core/pdf/pdf_builder.dart';

void main() {
  final page = img.Image(width: 400, height: 560);
  img.fill(page, color: img.ColorRgb8(255, 255, 255));
  final jpeg = Uint8List.fromList(img.encodeJpg(page));
  final font = ByteData.sublistView(File('assets/fonts/NotoSansArabic-Regular.ttf').readAsBytesSync());

  OcrPageResult ocr() => const OcrPageResult(engine: 'test', blocks: [
        OcrBlock([
          OcrLine(text: 'Invoice total 1250', left: .1, top: .1, width: .6, height: .04),
          OcrLine(text: 'فاتورة ضريبية', left: .5, top: .2, width: .4, height: .04),
        ]),
      ]);

  test('searchable PDF with Arabic + English invisible text layer', () async {
    final bytes = await PdfBuilder(textLayerFont: font).build(
      [PdfSourcePage(jpeg: jpeg, width: 400, height: 560, ocr: ocr())],
      const ExportOptions(title: 'Test'),
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    final out = Platform.environment['LOLOSCAN_PDF_OUT'];
    if (out != null) File('$out.searchable.pdf').writeAsBytesSync(bytes);
  });

  test('ID card front/back on A4', () async {
    final bytes = await PdfBuilder().buildIdCardA4(front: jpeg, back: jpeg, watermark: 'For bank use only');
    expect(bytes.length, greaterThan(1000));
    final out = Platform.environment['LOLOSCAN_PDF_OUT'];
    if (out != null) File('$out.idcard.pdf').writeAsBytesSync(bytes);
  });

  test('4 images per page tiles pages', () async {
    final pages = List.generate(5, (_) => PdfSourcePage(jpeg: jpeg, width: 400, height: 560));
    final bytes = await PdfBuilder().build(pages, const ExportOptions(imagesPerPage: 4));
    final out = Platform.environment['LOLOSCAN_PDF_OUT'];
    if (out != null) File('$out.grid.pdf').writeAsBytesSync(bytes);
    expect(PdfBuilder.estimateSize(pages), greaterThan(jpeg.length * 5));
  });
}
