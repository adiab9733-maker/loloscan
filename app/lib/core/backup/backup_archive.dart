import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../migration/file_kind.dart';
import '../migration/hashing.dart';
import 'backup_crypto.dart';

/// `.loloscanbackup` container, format version 1:
///
/// ```
/// "LOLOSCANBK" | u8 container version | u32 BE header length | header JSON | payload
/// ```
/// The payload is a ZIP (manifest.json, library.json, files/…), stored as is
/// or encrypted with [BackupCrypto]. The header is readable without the
/// password (so the app can show what a backup contains and ask for the
/// password) but authenticated as AAD, so it can't be altered either.
class BackupHeader {
  BackupHeader({
    required this.created,
    required this.appVersion,
    required this.encrypted,
    required this.payloadSha256,
    required this.payloadSize,
    required this.summary,
    this.formatVersion = currentFormat,
    this.salt,
    this.iterations,
    this.noncePrefix,
  });

  static const currentFormat = 1;
  static const containerVersion = 1;

  final int formatVersion;
  final DateTime created;
  final String appVersion;
  final bool encrypted;
  final String payloadSha256;
  final int payloadSize;

  /// documents, pages, bytes, scope (full|selective), folders.
  final Map<String, dynamic> summary;
  final Uint8List? salt;
  final int? iterations;
  final Uint8List? noncePrefix;

  Map<String, dynamic> toJson() => {
        'format': formatVersion,
        'created': created.toUtc().toIso8601String(),
        'appVersion': appVersion,
        'encrypted': encrypted,
        'payloadSha256': payloadSha256,
        'payloadSize': payloadSize,
        'summary': summary,
        if (encrypted) ...{
          'cipher': 'AES-256-GCM-STREAM-1MiB',
          'kdf': {'alg': 'PBKDF2-HMAC-SHA256', 'iterations': iterations, 'salt': base64.encode(salt!)},
          'noncePrefix': base64.encode(noncePrefix!),
        },
      };

  factory BackupHeader.fromJson(Map<String, dynamic> j) {
    final kdf = j['kdf'] as Map<String, dynamic>?;
    return BackupHeader(
      formatVersion: j['format'] as int,
      created: DateTime.parse(j['created'] as String),
      appVersion: j['appVersion'] as String,
      encrypted: j['encrypted'] as bool,
      payloadSha256: j['payloadSha256'] as String,
      payloadSize: j['payloadSize'] as int,
      summary: (j['summary'] as Map).cast<String, dynamic>(),
      salt: kdf == null ? null : base64.decode(kdf['salt'] as String),
      iterations: kdf?['iterations'] as int?,
      noncePrefix: j['noncePrefix'] == null ? null : base64.decode(j['noncePrefix'] as String),
    );
  }
}

class BackupFormatError implements Exception {
  const BackupFormatError(this.message);
  final String message;
  @override
  String toString() => 'BackupFormatError: $message';
}

class BackupArchive {
  /// Wraps the plaintext ZIP [payload] into [dest].
  static Future<BackupHeader> write({
    required File payload,
    required File dest,
    required String appVersion,
    required Map<String, dynamic> summary,
    String? password,
    int iterations = BackupCrypto.iterations,
  }) async {
    final encrypted = password != null && password.isNotEmpty;
    final salt = encrypted ? BackupCrypto.randomBytes(16) : null;
    final prefix = encrypted ? BackupCrypto.randomBytes(8) : null;
    final header = BackupHeader(
      created: DateTime.now(),
      appVersion: appVersion,
      encrypted: encrypted,
      payloadSha256: await sha256OfFile(payload.path),
      payloadSize: await payload.length(),
      summary: summary,
      salt: salt,
      iterations: encrypted ? iterations : null,
      noncePrefix: prefix,
    );
    final headerBytes = Uint8List.fromList(utf8.encode(jsonEncode(header.toJson())));
    final tmp = File('${dest.path}.part');
    final out = tmp.openWrite();
    try {
      out
        ..add(loloscanBackupMagic)
        ..add([BackupHeader.containerVersion])
        ..add((ByteData(4)..setUint32(0, headerBytes.length)).buffer.asUint8List())
        ..add(headerBytes);
      if (encrypted) {
        final key = BackupCrypto.deriveKey(password, salt!, iterations: iterations);
        await BackupCrypto.encryptFile(input: payload, out: out, key: key, noncePrefix: prefix!, header: headerBytes);
      } else {
        await out.addStream(payload.openRead());
      }
      await out.flush();
    } finally {
      await out.close();
    }
    // Atomic replace: a crash mid-write never leaves a half archive under
    // the final name.
    await tmp.rename(dest.path);
    return header;
  }

  static Future<(BackupHeader, Uint8List, int)> readHeader(File f) async {
    final raf = await f.open();
    try {
      final head = await raf.read(loloscanBackupMagic.length + 5);
      if (head.length < loloscanBackupMagic.length + 5 || sniffBytes(head) != FileKind.loloscanBackup) {
        throw const BackupFormatError('not a .loloscanbackup file');
      }
      final version = head[loloscanBackupMagic.length];
      if (version > BackupHeader.containerVersion) {
        throw BackupFormatError('made by a newer LoloScan (container v$version)');
      }
      final len = ByteData.sublistView(head, loloscanBackupMagic.length + 1).getUint32(0);
      if (len > 1 << 20) throw const BackupFormatError('header too large');
      final hb = await raf.read(len);
      if (hb.length != len) throw const BackupFormatError('truncated header');
      final header = BackupHeader.fromJson(jsonDecode(utf8.decode(hb)) as Map<String, dynamic>);
      if (header.formatVersion > BackupHeader.currentFormat) {
        throw BackupFormatError('made by a newer LoloScan (format v${header.formatVersion})');
      }
      return (header, hb, loloscanBackupMagic.length + 5 + len);
    } finally {
      await raf.close();
    }
  }

  /// Decrypts / copies the payload ZIP to [outZip] and checks its SHA-256.
  static Future<BackupHeader> extractPayload(File archive, File outZip, {String? password}) async {
    final (header, hb, offset) = await readHeader(archive);
    final sink = outZip.openWrite();
    try {
      if (header.encrypted) {
        if (password == null || password.isEmpty) throw const BackupAuthError();
        final key = BackupCrypto.deriveKey(password, header.salt!, iterations: header.iterations!);
        await BackupCrypto.decryptFile(
            input: archive, offset: offset, out: sink, key: key, noncePrefix: header.noncePrefix!, header: hb);
      } else {
        await sink.addStream(archive.openRead(offset));
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    if (await sha256OfFile(outZip.path) != header.payloadSha256) {
      throw const BackupFormatError('payload checksum mismatch (damaged backup)');
    }
    return header;
  }
}
