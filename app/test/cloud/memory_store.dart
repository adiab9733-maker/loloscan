import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:loloscan/core/cloud/cloud_store.dart';

/// In-memory CloudStore for engine tests. Counts uploads so tests can prove
/// incremental behaviour, and can simulate failures.
class MemoryStore extends CloudStore {
  final files = <String, Uint8List>{};
  final folders = <String>{''};
  int uploads = 0;
  int failUploadsAfter = -1;

  @override
  CloudProvider get provider => CloudProvider.webdav;

  String _n(String p) => p.split('/').where((s) => s.isNotEmpty).join('/');

  @override
  Future<CloudQuota?> quota() async => CloudQuota(used: files.values.fold<int>(0, (a, b) => a + b.length), total: 1 << 30);

  @override
  Future<List<CloudEntry>> list(String folder) async {
    final f = _n(folder);
    final prefix = f.isEmpty ? '' : '$f/';
    final out = <CloudEntry>[];
    for (final d in folders) {
      if (d.startsWith(prefix) && d != f && !d.substring(prefix.length).contains('/') && d.isNotEmpty) {
        out.add(CloudEntry(path: d, isFolder: true));
      }
    }
    for (final e in files.entries) {
      if (e.key.startsWith(prefix) && !e.key.substring(prefix.length).contains('/')) {
        out.add(CloudEntry(path: e.key, isFolder: false, size: e.value.length, etag: md5.convert(e.value).toString()));
      }
    }
    return out;
  }

  @override
  Future<CloudEntry?> stat(String path) async {
    final k = _n(path);
    if (files.containsKey(k)) {
      return CloudEntry(path: k, isFolder: false, size: files[k]!.length, etag: md5.convert(files[k]!).toString());
    }
    if (folders.contains(k)) return CloudEntry(path: k, isFolder: true);
    return null;
  }

  @override
  Future<void> createFolder(String path) async => folders.add(_n(path));

  void _count() {
    if (failUploadsAfter >= 0 && uploads >= failUploadsAfter) throw const SocketException('network down');
    uploads++;
  }

  @override
  Future<void> upload(String path, File file, {Progress? onProgress}) async {
    _count();
    files[_n(path)] = await file.readAsBytes();
  }

  @override
  Future<void> uploadBytes(String path, Uint8List bytes) async {
    _count();
    files[_n(path)] = Uint8List.fromList(bytes);
  }

  @override
  Future<void> download(String path, File dest, {Progress? onProgress}) async {
    final b = files[_n(path)];
    if (b == null) throw CloudNotFound(path);
    await dest.writeAsBytes(b);
  }

  @override
  Future<Uint8List?> readBytes(String path) async => files[_n(path)];

  @override
  Future<void> delete(String path) async {
    files.remove(_n(path));
    folders.remove(_n(path));
  }
}
