import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import '../migration/import_plan.dart';

/// Dart side of `FilesBridge.kt`. On platforms without the native side the
/// methods degrade honestly (null / empty), never pretend.
class FilesBridge {
  FilesBridge._() {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'sharedFilesAvailable') _shared.add(null);
    });
  }
  static final instance = FilesBridge._();

  static const _ch = MethodChannel('com.loloscan.app/files');
  final _shared = StreamController<void>.broadcast();

  /// Fires when another app shares files to LoloScan while it is running.
  Stream<void> get sharedFilesArrived => _shared.stream;

  bool get supported => Platform.isAndroid;

  /// Opens the system folder picker (internal storage, SD card, USB drive or
  /// a cloud document provider). [hint] is a path like `Documents/CamScanner`.
  Future<({String uri, String name})?> pickFolder({String? hint}) async {
    if (!supported) return null;
    final r = await _ch.invokeMapMethod<String, Object?>('pickTree', {'hint': hint});
    if (r == null) return null;
    return (uri: r['uri']! as String, name: r['name']! as String);
  }

  /// Copies the picked folder tree into [dest] and returns the entries with
  /// their original relative paths and modification times.
  Future<List<ImportSourceEntry>> copyFolder(String uri, Directory dest) async {
    final list = await _ch.invokeListMethod<Map<Object?, Object?>>('copyTree', {'uri': uri, 'dest': dest.path});
    return [for (final m in list ?? const []) _entry(m)];
  }

  /// Files shared to the app (from launch or later) that Dart hasn't taken yet.
  Future<List<ImportSourceEntry>> takeSharedFiles() async {
    if (!supported) return const [];
    final list = await _ch.invokeListMethod<Map<Object?, Object?>>('takeSharedFiles');
    return [for (final m in list ?? const []) _entry(m)];
  }

  Future<int?> freeBytes(String path) async {
    if (!supported) return null;
    return _ch.invokeMethod<int>('freeBytes', {'path': path});
  }

  /// Decodes HEIC to a quality-100 JPEG. False when the OS can't decode HEIC.
  Future<bool> heicToJpeg(String src, String dest) async {
    if (!supported) return false;
    return await _ch.invokeMethod<bool>('heicToJpeg', {'src': src, 'dest': dest}) ?? false;
  }

  static ImportSourceEntry _entry(Map<Object?, Object?> m) {
    final mod = m['modified'] as int?;
    return ImportSourceEntry(
      path: m['path']! as String,
      relPath: m['relPath']! as String,
      modified: mod == null || mod <= 0 ? null : DateTime.fromMillisecondsSinceEpoch(mod),
    );
  }
}
