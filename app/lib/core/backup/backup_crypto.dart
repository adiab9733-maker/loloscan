import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// Password-based authenticated encryption for `.loloscanbackup` archives.
///
/// * Key: PBKDF2-HMAC-SHA256, 600,000 iterations (OWASP 2023), 16-byte salt.
/// * Cipher: AES-256-GCM over 1 MiB chunks (STREAM construction). Each
///   chunk's nonce is an 8-byte random prefix + 4-byte big-endian counter;
///   the associated data binds the archive header, the chunk index and a
///   final-chunk flag, so reordering, truncation, appending or editing the
///   header all fail authentication.
class BackupCrypto {
  static const iterations = 600000;
  static const chunkSize = 1 << 20;
  static const tagBytes = 16;

  static Uint8List randomBytes(int n) {
    final r = Random.secure();
    return Uint8List.fromList(List<int>.generate(n, (_) => r.nextInt(256)));
  }

  static Uint8List deriveKey(String password, Uint8List salt, {int iterations = iterations}) {
    final kdf = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))..init(Pbkdf2Parameters(salt, iterations, 32));
    return kdf.process(Uint8List.fromList(password.codeUnits.isEmpty ? const [] : _utf8(password)));
  }

  static List<int> _utf8(String s) => Uint8List.fromList(const Utf8Codec().encode(s));

  static Uint8List _aad(Uint8List header, int index, bool last) {
    final b = BytesBuilder()
      ..add(header)
      ..add((ByteData(4)..setUint32(0, index)).buffer.asUint8List())
      ..addByte(last ? 1 : 0);
    return b.toBytes();
  }

  static Uint8List _nonce(Uint8List prefix, int index) =>
      Uint8List.fromList([...prefix, ...(ByteData(4)..setUint32(0, index)).buffer.asUint8List()]);

  static Uint8List _gcm(bool encrypt, Uint8List key, Uint8List nonce, Uint8List aad, Uint8List data) {
    final c = GCMBlockCipher(AESEngine())..init(encrypt, AEADParameters(KeyParameter(key), tagBytes * 8, nonce, aad));
    return c.process(data);
  }

  /// Encrypts [input] into [out] (appending). [header] is the plaintext
  /// archive header that must not be altered.
  static Future<void> encryptFile({
    required File input,
    required IOSink out,
    required Uint8List key,
    required Uint8List noncePrefix,
    required Uint8List header,
  }) async {
    final raf = await input.open();
    try {
      final total = await raf.length();
      var index = 0;
      var pos = 0;
      do {
        final n = min(chunkSize, total - pos);
        final chunk = await raf.read(n);
        pos += n;
        final last = pos >= total;
        out.add(_gcm(true, key, _nonce(noncePrefix, index), _aad(header, index, last), chunk));
        index++;
      } while (pos < total);
    } finally {
      await raf.close();
    }
  }

  /// Decrypts the chunk stream starting at [offset] of [input] into [out].
  /// Throws [BackupAuthError] on a wrong password or any tampering.
  static Future<void> decryptFile({
    required File input,
    required int offset,
    required IOSink out,
    required Uint8List key,
    required Uint8List noncePrefix,
    required Uint8List header,
  }) async {
    final raf = await input.open();
    try {
      final total = await raf.length();
      await raf.setPosition(offset);
      var pos = offset;
      var index = 0;
      do {
        final n = min(chunkSize + tagBytes, total - pos);
        if (n < tagBytes) throw const BackupAuthError();
        final chunk = await raf.read(n);
        pos += n;
        final last = pos >= total;
        try {
          out.add(_gcm(false, key, _nonce(noncePrefix, index), _aad(header, index, last), chunk));
        } on InvalidCipherTextException {
          throw const BackupAuthError();
        }
        index++;
      } while (pos < total);
    } finally {
      await raf.close();
    }
  }

  /// Single-shot helpers for small blobs (cloud snapshot manifests, objects).
  static Uint8List sealBytes(Uint8List key, Uint8List data, {Uint8List? aad}) {
    final nonce = randomBytes(12);
    return Uint8List.fromList([...nonce, ..._gcm(true, key, nonce, aad ?? Uint8List(0), data)]);
  }

  static Uint8List openBytes(Uint8List key, Uint8List sealed, {Uint8List? aad}) {
    if (sealed.length < 12 + tagBytes) throw const BackupAuthError();
    try {
      return _gcm(false, key, sealed.sublist(0, 12), aad ?? Uint8List(0), sealed.sublist(12));
    } on InvalidCipherTextException {
      throw const BackupAuthError();
    }
  }
}

/// Wrong password, or the archive was modified or truncated.
class BackupAuthError implements Exception {
  const BackupAuthError();
  @override
  String toString() => 'BackupAuthError: wrong password or damaged backup';
}
