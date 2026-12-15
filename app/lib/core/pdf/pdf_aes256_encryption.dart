import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

// The `pdf` package exposes [PdfEncryption] publicly but keeps the low-level
// object types it needs under src/. Pin the version in pubspec when upgrading.
// ignore_for_file: implementation_imports
import 'package:pdf/pdf.dart';
import 'package:pdf/src/pdf/format/bool.dart';
import 'package:pdf/src/pdf/format/dict.dart';
import 'package:pdf/src/pdf/format/num.dart';
import 'package:pdf/src/pdf/format/object_base.dart';
import 'package:pdf/src/pdf/format/string.dart';
import 'package:pointycastle/export.dart';

/// Which actions a reader may perform without the owner password.
class PdfPermissions {
  const PdfPermissions({
    this.print = true,
    this.printHighQuality = true,
    this.modify = false,
    this.copy = false,
    this.annotate = false,
    this.fillForms = true,
    this.accessibility = true,
    this.assemble = false,
  });

  const PdfPermissions.all()
      : print = true,
        printHighQuality = true,
        modify = true,
        copy = true,
        annotate = true,
        fillForms = true,
        accessibility = true,
        assemble = true;

  final bool print;
  final bool printHighQuality;
  final bool modify;
  final bool copy;
  final bool annotate;
  final bool fillForms;
  final bool accessibility;
  final bool assemble;

  /// The /P value (ISO 32000-2, Table 22) as a signed 32-bit integer.
  int get pValue {
    var p = 0xFFFFF0C0; // bits 7, 8 and 13..32 must be 1.
    if (print) p |= 1 << 2;
    if (modify) p |= 1 << 3;
    if (copy) p |= 1 << 4;
    if (annotate) p |= 1 << 5;
    if (fillForms) p |= 1 << 8;
    if (accessibility) p |= 1 << 9;
    if (assemble) p |= 1 << 10;
    if (printHighQuality) p |= 1 << 11;
    return p.toSigned(32);
  }
}

/// AES-256 Standard Security Handler (V5 / R6, ISO 32000-2) for the `pdf`
/// package, which ships only the abstract [PdfEncryption] hook.
///
/// Works fully offline. Output opens in Acrobat, Chrome, Preview, pdf.js,
/// qpdf and PDFium. The test suite decrypts output with pikepdf.
class PdfAes256Encryption extends PdfEncryption {
  PdfAes256Encryption(
    super.pdfDocument, {
    required String userPassword,
    String? ownerPassword,
    PdfPermissions permissions = const PdfPermissions(),
    Random? random,
  }) : _rnd = random ?? Random.secure() {
    final up = _prepPassword(userPassword);
    final op = _prepPassword(ownerPassword ?? _randomOwner());
    _fileKey = _bytes(32);

    final uvs = _bytes(8), uks = _bytes(8);
    final u = Uint8List.fromList([..._hash2B(up, uvs, Uint8List(0)), ...uvs, ...uks]);
    final ue = _aesCbcNoPad(_hash2B(up, uks, Uint8List(0)), Uint8List(16), _fileKey);

    final ovs = _bytes(8), oks = _bytes(8);
    final o = Uint8List.fromList([..._hash2B(op, ovs, u), ...ovs, ...oks]);
    final oe = _aesCbcNoPad(_hash2B(op, oks, u), Uint8List(16), _fileKey);

    final p = permissions.pValue;
    final permsPlain = Uint8List(16)
      ..setAll(0, [p & 0xFF, (p >> 8) & 0xFF, (p >> 16) & 0xFF, (p >> 24) & 0xFF])
      ..setAll(4, [0xFF, 0xFF, 0xFF, 0xFF])
      // The pdf package writes the XMP metadata stream unencrypted.
      ..setAll(8, ascii.encode('Fadb'))
      ..setAll(12, _bytes(4));
    final ecb = ECBBlockCipher(AESEngine())..init(true, KeyParameter(_fileKey));
    final perms = Uint8List(16);
    ecb.processBlock(permsPlain, 0, perms, 0);

    PdfString bin(Uint8List b) =>
        PdfString(b, format: PdfStringFormat.binary, encrypted: false);

    params
      ..['/Filter'] = const PdfName('/Standard')
      ..['/V'] = const PdfNum(5)
      ..['/R'] = const PdfNum(6)
      ..['/Length'] = const PdfNum(256)
      ..['/P'] = PdfNum(p)
      ..['/EncryptMetadata'] = const PdfBool(false)
      ..['/CF'] = PdfDict({
        '/StdCF': PdfDict({
          '/AuthEvent': const PdfName('/DocOpen'),
          '/CFM': const PdfName('/AESV3'),
          '/Length': const PdfNum(32),
        }),
      })
      ..['/StmF'] = const PdfName('/StdCF')
      ..['/StrF'] = const PdfName('/StdCF')
      ..['/O'] = bin(o)
      ..['/U'] = bin(u)
      ..['/OE'] = bin(oe)
      ..['/UE'] = bin(ue)
      ..['/Perms'] = bin(perms);
  }

  final Random _rnd;
  late final Uint8List _fileKey;

  @override
  Uint8List encrypt(Uint8List input, PdfObjectBase object) {
    final iv = _bytes(16);
    final cipher = PaddedBlockCipherImpl(PKCS7Padding(), CBCBlockCipher(AESEngine()))
      ..init(
        true,
        PaddedBlockCipherParameters<CipherParameters, CipherParameters>(
          ParametersWithIV<KeyParameter>(KeyParameter(_fileKey), iv),
          null,
        ),
      );
    return Uint8List.fromList([...iv, ...cipher.process(input)]);
  }

  Uint8List _bytes(int n) => Uint8List.fromList(List.generate(n, (_) => _rnd.nextInt(256)));

  String _randomOwner() => base64Url.encode(_bytes(24));

  /// UTF-8, truncated to 127 bytes. Full SASLprep is not applied; passwords
  /// are normalised to NFC by the UI layer before reaching here.
  static Uint8List _prepPassword(String pw) {
    final b = utf8.encode(pw);
    return Uint8List.fromList(b.length > 127 ? b.sublist(0, 127) : b);
  }

  /// Algorithm 2.B (ISO 32000-2, 7.6.4.3.4).
  static Uint8List _hash2B(Uint8List password, Uint8List salt, Uint8List udata) {
    var k = SHA256Digest().process(Uint8List.fromList([...password, ...salt, ...udata]));
    var i = 0;
    while (true) {
      final block = [...password, ...k, ...udata];
      final k1 = Uint8List(block.length * 64);
      for (var r = 0; r < 64; r++) {
        k1.setAll(r * block.length, block);
      }
      final e = _aesCbcNoPad(
        Uint8List.sublistView(k, 0, 16),
        Uint8List.sublistView(k, 16, 32),
        k1,
        aes128: true,
      );
      var sum = 0;
      for (var j = 0; j < 16; j++) {
        sum += e[j];
      }
      final Digest d = switch (sum % 3) {
        0 => SHA256Digest(),
        1 => SHA384Digest(),
        _ => SHA512Digest(),
      };
      k = d.process(e);
      i++;
      if (i >= 64 && e.last <= i - 32) break;
    }
    return Uint8List.sublistView(k, 0, 32);
  }

  static Uint8List _aesCbcNoPad(Uint8List key, Uint8List iv, Uint8List data, {bool aes128 = false}) {
    assert(data.length % 16 == 0);
    final k = aes128 ? Uint8List.sublistView(key, 0, 16) : key;
    final c = CBCBlockCipher(AESEngine())..init(true, ParametersWithIV(KeyParameter(k), iv));
    final out = Uint8List(data.length);
    for (var off = 0; off < data.length; off += 16) {
      c.processBlock(data, off, out, off);
    }
    return out;
  }
}
