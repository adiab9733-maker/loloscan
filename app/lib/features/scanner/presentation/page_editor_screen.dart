import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../../core/vision/enhancement.dart';
import '../../../core/vision/geometry.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../documents/presentation/library_providers.dart';
import '../application/scan_service.dart';
import 'quad_painter.dart';

/// Non-destructive page editor: crop (draggable corners with magnifier),
/// rotate, filters with live preview, manual adjustments, and
/// press-and-hold comparison with the original.
///
/// Edits either a saved page ([documentId] + [pageId]) or, straight from the
/// camera, an unsaved [capture]; then Save pops the new [EditRecipe] and the
/// scanner keeps it with the capture.
class PageEditorScreen extends ConsumerStatefulWidget {
  const PageEditorScreen({super.key, required String this.documentId, required String this.pageId})
      : capture = null,
        captureRecipe = null;
  const PageEditorScreen.capture({super.key, required Capture this.capture, required EditRecipe this.captureRecipe})
      : documentId = null,
        pageId = null;
  final String? documentId;
  final String? pageId;
  final Capture? capture;
  final EditRecipe? captureRecipe;

  @override
  ConsumerState<PageEditorScreen> createState() => _PageEditorScreenState();
}

enum _Tab { crop, filters, adjust }

class _PageEditorScreenState extends ConsumerState<PageEditorScreen> {
  late String _originalPath;
  late EditRecipe _recipe;
  late _Tab _tab = widget.capture != null ? _Tab.crop : _Tab.filters;
  Uint8List? _preview;
  Uint8List? _originalBytes;
  bool _comparing = false;
  bool _rendering = false;
  int? _dragIndex;
  Offset? _dragPos;

  @override
  void initState() {
    super.initState();
    if (widget.capture != null) {
      _originalPath = widget.capture!.path;
      _recipe = widget.captureRecipe!;
    } else {
      final page = ref.read(pagesProvider(widget.documentId!)).firstWhere((p) => p.id == widget.pageId);
      _originalPath = page.originalPath;
      _recipe = page.recipe;
    }
    File(_originalPath).readAsBytes().then((b) {
      _originalBytes = b;
      _renderPreview();
    });
  }

  Future<void> _renderPreview() async {
    if (_originalBytes == null) return;
    setState(() => _rendering = true);
    final out = await compute(renderInIsolate, RenderRequest(_originalBytes!, _recipe.toJson(), maxSide: 1400, jpegQuality: 85));
    if (mounted) {
      setState(() {
        _preview = out;
        _rendering = false;
      });
    }
  }

  void _update(EditRecipe r) {
    _recipe = r;
    _renderPreview();
  }

  Future<void> _save({bool all = false}) async {
    if (widget.capture != null) {
      // Unsaved capture: hand the recipe back to the scanner.
      Navigator.of(context).pop(_recipe);
      return;
    }
    final t = AppLocalizations.of(context);
    final svc = ref.read(scanServiceProvider);
    final page = ref.read(documentRepositoryProvider).pages(widget.documentId!).firstWhere((p) => p.id == widget.pageId);
    await runWithProgress(context, t.processing, () async {
      await svc.updateRecipe(page, _recipe);
      if (all) {
        for (final p in ref.read(documentRepositoryProvider).pages(widget.documentId!)) {
          if (p.id == page.id) continue;
          await svc.updateRecipe(p, p.recipe.copyWith(filter: _recipe.filter, adjustments: _recipe.adjustments));
        }
      }
    });
    ref.read(libraryRevisionProvider.notifier).bump();
    if (mounted) context.pop();
  }

  String _filterLabel(AppLocalizations t, ScanFilter f) => switch (f) {
        ScanFilter.original => t.filter_original,
        ScanFilter.autoEnhance => t.filter_autoEnhance,
        ScanFilter.magicColor => t.filter_magicColor,
        ScanFilter.magicBlackWhite => t.filter_magicBlackWhite,
        ScanFilter.grayscale => t.filter_grayscale,
        ScanFilter.highContrast => t.filter_highContrast,
        ScanFilter.bright => t.filter_bright,
        ScanFilter.soft => t.filter_soft,
        ScanFilter.clearText => t.filter_clearText,
        ScanFilter.professionalDocument => t.filter_professionalDocument,
        ScanFilter.receipt => t.filter_receipt,
        ScanFilter.whiteboard => t.filter_whiteboard,
        ScanFilter.photo => t.filter_photo,
        ScanFilter.night => t.filter_night,
      };

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (_tab) { _Tab.crop => t.crop, _Tab.filters => t.filters, _Tab.adjust => t.adjust }),
        actions: [
          IconButton(
            tooltip: t.rotate,
            icon: const Icon(Icons.rotate_right),
            onPressed: () => _update(_recipe.copyWith(quarterTurns: (_recipe.quarterTurns + 1) % 4)),
          ),
          if (_tab != _Tab.crop && widget.capture == null) TextButton(onPressed: () => _save(all: true), child: Text(t.applyToAll)),
          FilledButton(onPressed: _save, child: Text(t.save)),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _tab == _Tab.crop ? _cropView(scheme) : _previewView(t),
          ),
        ),
        if (_tab == _Tab.filters) _filterStrip(t),
        if (_tab == _Tab.adjust) _adjustPanel(t),
        NavigationBar(
          selectedIndex: _tab.index,
          onDestinationSelected: (i) => setState(() => _tab = _Tab.values[i]),
          destinations: [
            NavigationDestination(icon: const Icon(Icons.crop), label: t.crop),
            NavigationDestination(icon: const Icon(Icons.auto_fix_high), label: t.filters),
            NavigationDestination(icon: const Icon(Icons.tune), label: t.adjust),
          ],
        ),
      ]),
    );
  }

  Widget _previewView(AppLocalizations t) {
    final bytes = _comparing ? _originalBytes : _preview;
    return GestureDetector(
      onLongPressStart: (_) => setState(() => _comparing = true),
      onLongPressEnd: (_) => setState(() => _comparing = false),
      child: Stack(alignment: Alignment.center, children: [
        if (bytes != null) Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true),
        if (_rendering) const CircularProgressIndicator(),
        Align(
          alignment: Alignment.bottomCenter,
          child: Text(_comparing ? t.filter_original : t.compare, style: Theme.of(context).textTheme.labelSmall),
        ),
      ]),
    );
  }

  /// Corner editing on the original image, with a magnifier while dragging.
  Widget _cropView(ColorScheme scheme) {
    final file = File(_originalPath);
    return FutureBuilder<Size>(
      future: _imageSize(file),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final size = snap.data!;
        return Center(
          child: AspectRatio(
            aspectRatio: size.width / size.height,
            child: LayoutBuilder(builder: (context, box) {
              Offset toPx(Pt p) => Offset(p.x * box.maxWidth, p.y * box.maxHeight);
              return GestureDetector(
                onPanStart: (d) {
                  var best = 0;
                  var bestDist = double.infinity;
                  for (var i = 0; i < 4; i++) {
                    final dist = (toPx(_recipe.crop.points[i]) - d.localPosition).distance;
                    if (dist < bestDist) {
                      bestDist = dist;
                      best = i;
                    }
                  }
                  setState(() {
                    _dragIndex = bestDist < 60 ? best : null;
                    _dragPos = d.localPosition;
                  });
                },
                onPanUpdate: (d) {
                  if (_dragIndex == null) return;
                  final p = Pt((d.localPosition.dx / box.maxWidth).clamp(0, 1), (d.localPosition.dy / box.maxHeight).clamp(0, 1));
                  final next = _recipe.crop.copyWithIndex(_dragIndex!, p);
                  if (!next.isConvex) return;
                  setState(() {
                    _recipe = _recipe.copyWith(crop: next);
                    _dragPos = d.localPosition;
                  });
                },
                onPanEnd: (_) {
                  setState(() {
                    _dragIndex = null;
                    _dragPos = null;
                  });
                  _renderPreview();
                },
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned.fill(child: Image.file(file, fit: BoxFit.fill, cacheWidth: 1400)),
                  Positioned.fill(
                    child: CustomPaint(
                        painter: QuadPainter(
                            quad: _recipe.crop, color: scheme.primary, handles: true, activeIndex: _dragIndex, outlined: true)),
                  ),
                  if (_dragPos != null)
                    Positioned(
                      left: _dragPos!.dx - 60,
                      top: _dragPos!.dy - 160,
                      child: const RawMagnifier(
                        size: Size(120, 120),
                        magnificationScale: 2.5,
                        focalPointOffset: Offset(0, 100),
                        decoration: MagnifierDecoration(shape: CircleBorder(side: BorderSide(color: Colors.white, width: 3))),
                      ),
                    ),
                ]),
              );
            }),
          ),
        );
      },
    );
  }

  /// Oriented (EXIF-applied) aspect of the original, decoded at tiny size.
  Future<Size> _imageSize(File f) async {
    final buffer = await ui.ImmutableBuffer.fromFilePath(f.path);
    final codec = await ui.instantiateImageCodecFromBuffer(buffer, targetWidth: 64);
    final frame = await codec.getNextFrame();
    final size = Size(frame.image.width.toDouble(), frame.image.height.toDouble());
    frame.image.dispose();
    codec.dispose();
    return size;
  }

  Widget _filterStrip(AppLocalizations t) => SizedBox(
        height: 56,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            for (final f in ScanFilter.values)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(_filterLabel(t, f)),
                  selected: _recipe.filter == f,
                  onSelected: (_) => _update(_recipe.copyWith(filter: f)),
                ),
              ),
          ],
        ),
      );

  Widget _adjustPanel(AppLocalizations t) {
    final a = _recipe.adjustments;
    Widget slider(String label, double v, double min, double max, Adjustments Function(double) apply) => Row(children: [
          SizedBox(width: 96, child: Padding(padding: const EdgeInsetsDirectional.only(start: 16), child: Text(label))),
          Expanded(
            child: Slider(
              value: v.clamp(min, max),
              min: min,
              max: max,
              onChanged: (x) => setState(() => _recipe = _recipe.copyWith(adjustments: apply(x))),
              onChangeEnd: (_) => _renderPreview(),
            ),
          ),
        ]);
    return Column(children: [
      slider(t.brightness, a.brightness, -0.5, 0.5, (x) => a.copyWith(brightness: x)),
      slider(t.contrast, a.contrast, -0.5, 0.8, (x) => a.copyWith(contrast: x)),
      slider(t.saturation, a.saturation, -1, 1, (x) => a.copyWith(saturation: x)),
      slider(t.exposure, a.exposure, -1.5, 1.5, (x) => a.copyWith(exposure: x)),
      slider(t.gamma, a.gamma, 0.4, 2.5, (x) => a.copyWith(gamma: x)),
    ]);
  }
}
