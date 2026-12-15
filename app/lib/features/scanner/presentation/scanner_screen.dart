import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/vision/document_detector.dart';
import '../../../core/vision/geometry.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../backup/application/background_jobs.dart';
import '../../backup/application/backup_settings.dart';
import '../../settings/settings_controller.dart';
import '../application/scan_service.dart';
import '../domain/scan_mode.dart';
import 'quad_painter.dart';

class _LumaFrame {
  const _LumaFrame(this.bytes, this.width, this.height, this.stride);
  final Uint8List bytes;
  final int width;
  final int height;
  final int stride;
}

FrameAnalysis _analyze(_LumaFrame f) =>
    const DocumentDetector(workingSize: 200).analyzeLuma(f.bytes, f.width, f.height, rowStride: f.stride);

/// Camera with live edge detection, auto-capture, batch mode and the
/// specialised scan modes. Designed for one-handed use: every control sits
/// in the bottom third of the screen.
class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key, this.mode = ScanMode.document, this.appendTo, this.resumeSessionId});
  final ScanMode mode;

  /// Id of an interrupted session to restore captures from.
  final String? resumeSessionId;

  /// When set, new pages are appended to this document.
  final String? appendTo;

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> with WidgetsBindingObserver {
  CameraController? _camera;
  late ScanMode _mode = widget.mode;
  final _captures = <Capture>[];
  final _tracker = StabilityTracker();
  final _sessionId = const Uuid().v4();
  FrameAnalysis? _analysis;
  double _progress = 0;
  bool _analysing = false;
  bool _capturing = false;
  DateTime _lastAnalysis = DateTime(0);
  FlashMode _flash = FlashMode.off;
  double _zoom = 1, _maxZoom = 1;
  String? _error;

  bool get _auto => ref.read(settingsProvider).autoCapture;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final pending = ref.read(documentRepositoryProvider).pendingScanSession();
    final resumeId = widget.resumeSessionId;
    if (pending != null && pending['id'] == resumeId) {
      _captures.addAll((pending['captures'] as List).map((e) => Capture.fromJson(e as Map<String, dynamic>)));
      ref.read(documentRepositoryProvider).clearScanSession(resumeId!);
    }
    if (_mode == ScanMode.qr) {
      WidgetsBinding.instance.addPostFrameCallback((_) => context.pushReplacement(Routes.qr));
    } else {
      _initCamera();
    }
  }

  Future<void> _initCamera() async {
    try {
      final cams = await availableCameras();
      final back = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cams.first);
      final c = CameraController(back, ResolutionPreset.max, enableAudio: false, imageFormatGroup: ImageFormatGroup.yuv420);
      await c.initialize();
      await c.setFlashMode(_flash);
      _maxZoom = (await c.getMaxZoomLevel()).clamp(1, 8);
      await c.startImageStream(_onFrame);
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => _camera = c);
    } on CameraException catch (e) {
      setState(() => _error = e.description ?? e.code);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _camera;
    if (c == null || !c.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _camera = null;
      c.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    super.dispose();
  }

  /// Throttled to ~6 analyses/s; skipped entirely while one is running.
  void _onFrame(CameraImage frame) {
    final now = DateTime.now();
    if (_analysing || _capturing || now.difference(_lastAnalysis).inMilliseconds < 160) return;
    _analysing = true;
    _lastAnalysis = now;
    final y = frame.planes.first;
    final data = _LumaFrame(Uint8List.fromList(y.bytes), frame.width, frame.height, y.bytesPerRow);
    compute(_analyze, data).then((a) {
      if (!mounted) return;
      final rotated = a.quad == null ? null : _toPreview(a.quad!);
      final analysis = FrameAnalysis(quad: rotated, confidence: a.confidence, sharpness: a.sharpness, meanLuma: a.meanLuma);
      final progress = _tracker.push(analysis);
      setState(() {
        _analysis = analysis;
        _progress = progress;
      });
      if (_auto && progress >= 1) _capture();
    }).whenComplete(() => _analysing = false);
  }

  /// Camera frames arrive in sensor orientation; the preview is shown upright.
  Quad _toPreview(Quad q) {
    final rot = _camera?.description.sensorOrientation ?? 90;
    Pt f(Pt p) => switch (rot) {
          90 => Pt(1 - p.y, p.x),
          180 => Pt(1 - p.x, 1 - p.y),
          270 => Pt(p.y, 1 - p.x),
          _ => p,
        };
    return Quad.fromUnordered(q.points.map(f).toList());
  }

  Future<void> _capture() async {
    final c = _camera;
    if (c == null || _capturing) return;
    setState(() => _capturing = true);
    HapticFeedback.mediumImpact();
    try {
      await c.stopImageStream();
      final shot = await c.takePicture();
      final svc = ref.read(scanServiceProvider);
      final kept = await svc.keepOriginal(shot.path);
      final quad = await svc.detect(kept);
      if (_mode.splitSpread) {
        // Open book: split the spread into left and right pages.
        final q = quad ?? Quad.full;
        final topMid = Pt((q.tl.x + q.tr.x) / 2, (q.tl.y + q.tr.y) / 2);
        final botMid = Pt((q.bl.x + q.br.x) / 2, (q.bl.y + q.br.y) / 2);
        _captures
          ..add(Capture(path: kept, quad: Quad(q.tl, topMid, botMid, q.bl)))
          ..add(Capture(path: kept, quad: Quad(topMid, q.tr, q.br, botMid)));
      } else {
        _captures.add(Capture(path: kept, quad: quad));
      }
      ref.read(documentRepositoryProvider).saveScanSession(
          _sessionId, _mode.name, {'captures': _captures.map((c) => c.toJson()).toList(), 'appendTo': widget.appendTo});
      _tracker.reset();
      if (!_mode.multiPage && !(_mode.twoSided && _captures.length < 2)) {
        await _finish();
        return;
      }
      await c.startImageStream(_onFrame);
    } on CameraException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.description ?? e.code)));
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _importFromGallery() async {
    final files = await ImagePicker().pickMultiImage(requestFullMetadata: false);
    if (files.isEmpty) return;
    final svc = ref.read(scanServiceProvider);
    for (final f in files) {
      final kept = await svc.keepOriginal(f.path);
      _captures.add(Capture(path: kept, quad: await svc.detect(kept)));
    }
    setState(() {});
  }

  Future<void> _finish() async {
    if (_captures.isEmpty) return;
    final t = AppLocalizations.of(context);
    final svc = ref.read(scanServiceProvider);
    await _camera?.dispose();
    _camera = null;
    if (!mounted) return;
    final docId = await runWithProgress(context, t.processing, () async {
      if (widget.appendTo != null) {
        for (final c in _captures) {
          await svc.addCapture(widget.appendTo!, c, _mode);
        }
        await svc.refreshSize(widget.appendTo!);
        return widget.appendTo!;
      }
      return (await svc.createFromCaptures(_captures, _mode)).id;
    });
    ref.read(documentRepositoryProvider).clearScanSession(_sessionId);
    ref.read(libraryRevisionProvider.notifier).bump();
    if (docId != null) unawaited(BackgroundJobs.afterLibraryChange(ref.read(backupSettingsProvider)).catchError((_) {}));
    if (!mounted) return;
    if (docId == null) return context.pop();
    widget.appendTo != null ? context.pop() : context.pushReplacement(Routes.document(docId));
  }

  String _hint(AppLocalizations t) {
    if (_mode.twoSided) return _captures.isEmpty ? t.idFront : t.idBack;
    final a = _analysis;
    if (a == null || a.quad == null) return a?.isLowLight == true ? t.tooDark : t.noDocument;
    if (a.isLowLight) return t.tooDark;
    if (a.isBlurry) return t.tooBlurry;
    return t.holdSteady;
  }

  String _modeLabel(AppLocalizations t, ScanMode m) => switch (m) {
        ScanMode.document => t.scanModeDocument,
        ScanMode.book => t.scanModeBook,
        ScanMode.idCard => t.scanModeIdCard,
        ScanMode.passport => t.scanModePassport,
        ScanMode.receipt => t.scanModeReceipt,
        ScanMode.whiteboard => t.scanModeWhiteboard,
        ScanMode.businessCard => t.scanModeBusinessCard,
        ScanMode.photo => t.scanModePhoto,
        ScanMode.qr => t.scanModeQr,
      };

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final auto = ref.watch(settingsProvider).autoCapture;
    final c = _camera;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(children: [
            // Top bar: close, flash, auto/manual.
            Row(children: [
              IconButton(color: Colors.white, icon: const Icon(Icons.close), onPressed: () => context.pop()),
              const Spacer(),
              IconButton(
                color: Colors.white,
                icon: Icon(switch (_flash) {
                  FlashMode.off => Icons.flash_off,
                  FlashMode.auto => Icons.flash_auto,
                  _ => Icons.highlight,
                }),
                onPressed: () async {
                  final next = switch (_flash) { FlashMode.off => FlashMode.auto, FlashMode.auto => FlashMode.torch, _ => FlashMode.off };
                  await c?.setFlashMode(next);
                  setState(() => _flash = next);
                },
              ),
              TextButton(
                onPressed: () => ref.read(settingsProvider.notifier).setAutoCapture(!auto),
                child: Text(auto ? t.autoCapture : t.manualCapture, style: const TextStyle(color: Colors.white)),
              ),
            ]),
            Expanded(
              child: _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.white)))
                  : c == null
                      ? const Center(child: CircularProgressIndicator())
                      : Center(
                          child: AspectRatio(
                            aspectRatio: 1 / c.value.aspectRatio,
                            child: LayoutBuilder(builder: (context, box) {
                              return GestureDetector(
                                onTapUp: (d) {
                                  final p = Offset(d.localPosition.dx / box.maxWidth, d.localPosition.dy / box.maxHeight);
                                  c.setFocusPoint(p);
                                  c.setExposurePoint(p);
                                },
                                onScaleUpdate: (d) {
                                  final z = (_zoom * d.scale).clamp(1.0, _maxZoom);
                                  c.setZoomLevel(z);
                                },
                                onScaleEnd: (_) async => _zoom = await c.getMinZoomLevel() > _zoom ? 1 : _zoom,
                                child: Stack(fit: StackFit.expand, children: [
                                  CameraPreview(c),
                                  CustomPaint(painter: QuadPainter(quad: _analysis?.quad, color: scheme.primary, progress: _progress)),
                                  if (_mode.aspect != null && _analysis?.quad == null)
                                    Center(
                                      child: FractionallySizedBox(
                                        widthFactor: 0.85,
                                        child: AspectRatio(
                                          aspectRatio: _mode.aspect!,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              border: Border.all(color: Colors.white70, width: 2),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  Align(
                                    alignment: const Alignment(0, -0.92),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                                      child: Text(_hint(t), style: const TextStyle(color: Colors.white)),
                                    ),
                                  ),
                                ]),
                              );
                            }),
                          ),
                        ),
            ),
            // Mode selector.
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final m in ScanMode.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        selected: m == _mode,
                        avatar: Icon(m.icon, size: 18),
                        label: Text(_modeLabel(t, m)),
                        onSelected: (_) {
                          if (m == ScanMode.qr) {
                            context.pushReplacement(Routes.qr);
                            return;
                          }
                          setState(() => _mode = m);
                        },
                      ),
                    ),
                ],
              ),
            ),
            // Shutter row.
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(children: [
                SizedBox(
                  width: 64,
                  height: 64,
                  child: _captures.isEmpty
                      ? IconButton(color: Colors.white, icon: const Icon(Icons.photo_library_outlined), onPressed: _importFromGallery)
                      : Badge(
                          label: Text('${_captures.length}'),
                          child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.file(File(_captures.last.path), fit: BoxFit.cover, cacheWidth: 128)),
                        ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: _capture,
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox(
                      width: 84,
                      height: 84,
                      child: CircularProgressIndicator(value: auto ? _progress : 0, strokeWidth: 4, color: scheme.primary, backgroundColor: Colors.white24),
                    ),
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(color: _capturing ? Colors.white54 : Colors.white, shape: BoxShape.circle),
                    ),
                  ]),
                ),
                const Spacer(),
                SizedBox(
                  width: 64,
                  height: 64,
                  child: _captures.isEmpty
                      ? null
                      : IconButton.filled(icon: const Icon(Icons.check), onPressed: _finish, tooltip: t.done),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
