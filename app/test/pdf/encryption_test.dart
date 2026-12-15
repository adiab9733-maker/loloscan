import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:loloscan/core/pdf/pdf_aes256_encryption.dart';

void main() {
  test('writes an AES-256 encrypted PDF', () async {
    final doc = pw.Document();
    doc.addPage(pw.Page(build: (_) => pw.Text('Secret page')));
    doc.document.encryption = PdfAes256Encryption(doc.document,
        userPassword: 'user123', ownerPassword: 'owner456');
    final bytes = await doc.save();
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    final out = Platform.environment['LOLOSCAN_PDF_OUT'];
    if (out != null) File(out).writeAsBytesSync(bytes);
  });
}
