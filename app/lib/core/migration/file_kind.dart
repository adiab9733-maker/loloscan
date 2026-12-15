import 'dart:io';
import 'dart:typed_data';

/// What an import candidate is, decided from its leading bytes (magic
/// numbers), not from the file name: exported files are often renamed.
enum FileKind { pdf, jpeg, png, tiff, webp, heic, zip, loloscanBackup, unsupported }

extension FileKindX on FileKind {
  bool get isImage => const {FileKind.jpeg, FileKind.png, FileKind.tiff, FileKind.webp, FileKind.heic}.contains(this);
  bool get isDocument => this == FileKind.pdf || isImage;
}

/// Magic for `.loloscanbackup` archives (see core/backup/backup_format.dart).
final loloscanBackupMagic = Uint8List.fromList('LOLOSCANBK'.codeUnits);

FileKind sniffBytes(List<int> b) {
  bool at(int off, List<int> sig) {
    if (b.length < off + sig.length) return false;
    for (var i = 0; i < sig.length; i++) {
      if (b[off + i] != sig[i]) return false;
    }
    return true;
  }

  if (at(0, loloscanBackupMagic)) return FileKind.loloscanBackup;
  if (at(0, const [0x25, 0x50, 0x44, 0x46])) return FileKind.pdf; // %PDF
  if (at(0, const [0xFF, 0xD8, 0xFF])) return FileKind.jpeg;
  if (at(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) return FileKind.png;
  if (at(0, const [0x49, 0x49, 0x2A, 0x00]) || at(0, const [0x4D, 0x4D, 0x00, 0x2A])) return FileKind.tiff;
  if (at(0, const [0x52, 0x49, 0x46, 0x46]) && at(8, const [0x57, 0x45, 0x42, 0x50])) return FileKind.webp;
  if (at(4, const [0x66, 0x74, 0x79, 0x70])) {
    // ISO-BMFF: ftyp box, brand at offset 8.
    final brand = String.fromCharCodes(b.sublist(8, 12));
    if (const {'heic', 'heix', 'hevc', 'hevx', 'mif1', 'msf1', 'heim', 'heis'}.contains(brand)) return FileKind.heic;
  }
  if (at(0, const [0x50, 0x4B, 0x03, 0x04]) || at(0, const [0x50, 0x4B, 0x05, 0x06])) return FileKind.zip;
  // Some PDFs carry a few junk bytes before the header (allowed by the spec
  // within the first 1024 bytes).
  final head = String.fromCharCodes(b.take(1024));
  if (head.contains('%PDF-')) return FileKind.pdf;
  return FileKind.unsupported;
}

Future<FileKind> sniffFile(String path) async {
  final f = File(path);
  final raf = await f.open();
  try {
    return sniffBytes(await raf.read(1024));
  } finally {
    await raf.close();
  }
}
