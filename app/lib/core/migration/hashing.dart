import 'dart:io';

import 'package:crypto/crypto.dart';

/// Streams the file through SHA-256 so multi-hundred-megabyte PDFs never
/// sit in memory at once. Returns lowercase hex.
Future<String> sha256OfFile(String path) async {
  final digest = await sha256.bind(File(path).openRead()).first;
  return digest.toString();
}

String sha256OfBytes(List<int> bytes) => sha256.convert(bytes).toString();
