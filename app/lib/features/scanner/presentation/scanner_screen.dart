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
import '../../../core/theme/brand.dart';
import '../../../core/vision/document_detector.dart';
import '../../../core/vision/enhancement.dart';
import '../../../core/vision/geometry.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../backup/application/background_jobs.dart';
import '../../backup/application/backup_settings.dart';
import '../../settings/settings_controller.dart';
import '../application/scan_service.dart';
import '../domain/scan_mode.dart';
import 'capture_review_screen.dart';
import 'page_editor_screen.dart';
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
  // A resumed scan keeps its session id, so its draft stays until saved.
  late final _sessionId = widget.resumeSessionId ?? const Uuid().v4();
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
      final c = CameraController(
        back,
        ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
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
    compute(_analyze, data)
        .then((a) {
          if (!mounted) return;
          final rotated = a.quad == null ? null : _toPreview(a.quad!);
          final analysis = FrameAnalysis(
            quad: rotated,
            confidence: a.confidence,
            sharpness: a.sharpness,
            meanLuma: a.meanLuma,
            coversFrame: a.coversFrame,
          );
          final progress = _tracker.push(analysis);
          setState(() {
            _analysis = analysis;
            _progress = progress;
          });
          if (_auto && progress >= 1) _capture();
        })
        .whenComplete(() => _analysing = false);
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
      final found = await svc.detectCrop(kept);
      final quad = found.quad;
      _tellNoCrop(found.noCrop);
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
      _saveSession();
      _tracker.reset();
      if (!_mode.multiPage && !(_mode.twoSided && _captures.length < 2)) {
        // Show the corners before saving instead of cropping unseen.
        if (await _review()) return;
      }
      if (mounted && identical(_camera, c)) await c.startImageStream(_onFrame);
    } on CameraException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.description ?? e.code)));
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  /// Keeps the unsaved captures in the database, so a crash or a failed save
  /// never loses them. Cleared only once the document exists.
  void _saveSession() {
    final repo = ref.read(documentRepositoryProvider);
    if (_captures.isEmpty) {
      repo.clearScanSession(_sessionId);
      return;
    }
    repo.saveScanSession(_sessionId, _mode.name, {
      'captures': _captures.map((c) => c.toJson()).toList(),
      'appendTo': widget.appendTo,
    });
  }

  /// Deletes capture files that no remaining capture uses (a book spread
  /// shares one file between two pages).
  Future<void> _deleteUnused(Iterable<Capture> removed) async {
    final kept = _captures.map((c) => c.path).toSet();
    await ref.read(scanServiceProvider).deleteFiles(removed.map((c) => c.path).toSet().difference(kept));
  }

  /// Says why a capture is kept whole, instead of cropping it wrongly.
  void _tellNoCrop(NoCropReason? reason) {
    if (reason == null || !mounted) return;
    final t = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(reason == NoCropReason.fillsFrame ? t.noCropFillsFrame : t.noCropNotFound),
        duration: const Duration(seconds: 3),
      ));
  }

  void _applyCaptures(List<Capture> next) {
    final removed = _captures.where((c) => !next.contains(c)).toList();
    setState(
      () => _captures
        ..clear()
        ..addAll(next),
    );
    _saveSession();
    unawaited(_deleteUnused(removed));
  }

  /// Opens the review screen (corners drawn on every page). Returns true when
  /// the user saved, which also creates the document.
  Future<bool> _review() async {
    if (_captures.isEmpty) return false;
    final result = await Navigator.of(context).push<CaptureReview>(MaterialPageRoute(
        builder: (_) => CaptureReviewScreen(captures: List.of(_captures), defaultFilter: _mode.defaultFilter)));
    if (result == null || !mounted) return false;
    _applyCaptures(result.captures);
    if (!result.save || _captures.isEmpty) return false;
    await _finish();
    return true;
  }

  /// Opens the page editor on the last capture, straight from the camera.
  Future<void> _editLast() async {
    if (_captures.isEmpty) return;
    final i = _captures.length - 1;
    final c = _captures[i];
    final recipe = await Navigator.of(context).push<EditRecipe>(MaterialPageRoute(
        builder: (_) => PageEditorScreen.capture(capture: c, captureRecipe: c.recipeFor(_mode.defaultFilter))));
    if (recipe == null || !mounted) return;
    setState(() => _captures[i] = c.withRecipe(recipe));
    _saveSession();
  }

  /// Review from the camera: pauses frame analysis while the review is open.
  Future<void> _reviewFromCamera() async {
    final c = _camera;
    final streaming = c?.value.isStreamingImages ?? false;
    if (streaming) await c!.stopImageStream();
    final saved = await _review();
    if (!saved && streaming && mounted && identical(_camera, c)) await c!.startImageStream(_onFrame);
  }

  /// Asks before leaving with unsaved pages; on discard deletes their files
  /// and the draft. Returns true when the screen may close.
  Future<bool> _confirmExit() async {
    if (_captures.isEmpty) return true;
    final t = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.discardScanTitle),
        content: Text(t.discardScanBody(_captures.length)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t.keepScanning)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t.discard)),
        ],
      ),
    );
    if (discard != true) return false;
    final removed = List.of(_captures);
    _captures.clear();
    _saveSession();
    await _deleteUnused(removed);
    return true;
  }

  Future<void> _close() async {
    if (await _confirmExit() && mounted) context.pop();
  }

  Future<void> _importFromGallery() async {
    final files = await ImagePicker().pickMultiImage(requestFullMetadata: false);
    if (files.isEmpty) return;
    final svc = ref.read(scanServiceProvider);
    for (final f in files) {
      final kept = await svc.keepOriginal(f.path);
      final found = await svc.detectCrop(kept);
      _captures.add(Capture(path: kept, quad: found.quad));
      if (files.length == 1) _tellNoCrop(found.noCrop);
    }
    _saveSession();
    setState(() {});
  }

  Future<void> _finish() async {
    if (_captures.isEmpty) return;
    final t = AppLocalizations.of(context);
    final svc = ref.read(scanServiceProvider);
    await _camera?.dispose();
    _camera = null;
    if (!mounted) return;
    _saveSession();
    Object? failure;
    final docId = await runWithProgress(context, t.processing, () async {
      try {
        if (widget.appendTo != null) {
          for (final c in _captures) {
            await svc.addCapture(widget.appendTo!, c, _mode);
          }
          await svc.refreshSize(widget.appendTo!);
          return widget.appendTo!;
        }
        return (await svc.createFromCaptures(_captures, _mode)).id;
      } catch (e) {
        failure = e;
        return null;
      }
    });
    ref.read(libraryRevisionProvider.notifier).bump();
    if (docId == null) {
      // Keep the draft so nothing is lost, and tell the user on the home
      // screen, where the scan can be resumed.
      final message = failure is FileSystemException
          ? (failure as FileSystemException).message
          : '${failure ?? t.processing}';
      ref.read(scanErrorProvider.notifier).report(ScanError(message, _sessionId, _mode.name, appendTo: widget.appendTo));
      if (mounted) context.pop();
      return;
    }
    // The document exists now, so the draft can go.
    ref.read(documentRepositoryProvider).clearScanSession(_sessionId);
    unawaited(BackgroundJobs.afterLibraryChange(ref.read(backupSettingsProvider)).catchError((_) {}));
    if (!mounted) return;
    widget.appendTo != null ? context.pop() : context.pushReplacement(Routes.document(docId));
  }

  String _hint(AppLocalizations t) {
    if (_mode.twoSided) return _captures.isEmpty ? t.idFront : t.idBack;
    final a = _analysis;
    if (a?.coversFrame == true) return t.noCropFillsFrame;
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
    return PopScope(
      canPop: _captures.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: Column(
              children: [
                // Top bar: close, flash, auto/manual.
                Row(
                  children: [
                    IconButton(color: Colors.white, icon: const Icon(Icons.close), onPressed: _close),
                    const Spacer(),
                    if (_captures.isNotEmpty)
                      IconButton(
                        color: Colors.white,
                        tooltip: t.editPage,
                        icon: const Icon(Icons.crop),
                        onPressed: _capturing ? null : _editLast,
                      ),
                    IconButton(
                      color: Colors.white,
                      icon: Icon(switch (_flash) {
                        FlashMode.off => Icons.flash_off,
                        FlashMode.auto => Icons.flash_auto,
                        _ => Icons.highlight,
                      }),
                      onPressed: () async {
                        final next = switch (_flash) {
                          FlashMode.off => FlashMode.auto,
                          FlashMode.auto => FlashMode.torch,
                          _ => FlashMode.off,
                        };
                        await c?.setFlashMode(next);
                        setState(() => _flash = next);
                      },
                    ),
                    TextButton(
                      onPressed: () => ref.read(settingsProvider.notifier).setAutoCapture(!auto),
                      child: Text(auto ? t.autoCapture : t.manualCapture, style: const TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
                Expanded(
                  child: _error != null
                      ? Center(
                          child: Text(_error!, style: const TextStyle(color: Colors.white)),
                        )
                      : c == null
                      ? const Center(child: CircularProgressIndicator())
                      : Center(
                          child: AspectRatio(
                            aspectRatio: 1 / c.value.aspectRatio,
                            child: LayoutBuilder(
                              builder: (context, box) {
                                return GestureDetector(
                                  onTapUp: (d) {
                                    final p = Offset(
                                      d.localPosition.dx / box.maxWidth,
                                      d.localPosition.dy / box.maxHeight,
                                    );
                                    c.setFocusPoint(p);
                                    c.setExposurePoint(p);
                                  },
                                  onScaleUpdate: (d) {
                                    final z = (_zoom * d.scale).clamp(1.0, _maxZoom);
                                    c.setZoomLevel(z);
                                  },
                                  onScaleEnd: (_) async => _zoom = await c.getMinZoomLevel() > _zoom ? 1 : _zoom,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      CameraPreview(c),
                                      CustomPaint(
                                        painter: QuadPainter(
                                          quad: _analysis?.quad,
                                          color: Brand.mint,
                                          progress: _progress,
                                          handles: true,
                                          outlined: true,
                                        ),
                                      ),
                                      // Static guide in every mode while nothing is detected:
                                      // the mode's card shape, or an A4 page.
                                      if (_analysis?.quad == null)
                                        Center(
                                          child: FractionallySizedBox(
                                            widthFactor: 0.85,
                                            child: AspectRatio(
                                              aspectRatio: _mode.aspect ?? 1 / 1.4142,
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  border: Border.all(color: Colors.black54, width: 5),
                                                  borderRadius: BorderRadius.circular(12),
                                                ),
                                                child: DecoratedBox(
                                                  decoration: BoxDecoration(
                                                    border: Border.all(color: Colors.white, width: 2),
                                                    borderRadius: BorderRadius.circular(9),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      Align(
                                        alignment: const Alignment(0, -0.92),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: Colors.black54,
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Text(_hint(t), style: const TextStyle(color: Colors.white)),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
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
                  child: Row(
                    children: [
                      SizedBox(
                        width: 64,
                        height: 64,
                        child: _captures.isEmpty
                            ? IconButton(
                                color: Colors.white,
                                icon: const Icon(Icons.photo_library_outlined),
                                onPressed: _importFromGallery,
                              )
                            : Semantics(
                                button: true,
                                label: t.reviewCaptures,
                                child: InkWell(
                                  onTap: _capturing ? null : _reviewFromCamera,
                                  borderRadius: BorderRadius.circular(8),
                                  child: Badge(
                                    label: Text('${_captures.length}'),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.file(File(_captures.last.path), fit: BoxFit.cover, cacheWidth: 128),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: _capture,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 84,
                              height: 84,
                              child: CircularProgressIndicator(
                                value: auto ? _progress : 0,
                                strokeWidth: 4,
                                color: scheme.primary,
                                backgroundColor: Colors.white24,
                              ),
                            ),
                            Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                color: _capturing ? Colors.white54 : Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      SizedBox(
                        width: 64,
                        height: 64,
                        child: _captures.isEmpty
                            ? null
                            : IconButton.filled(icon: const Icon(Icons.check), onPressed: _reviewFromCamera,
                                tooltip: t.done),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
