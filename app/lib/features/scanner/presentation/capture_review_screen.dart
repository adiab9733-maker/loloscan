import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/vision/enhancement.dart';
import '../../../core/vision/geometry.dart';
import '../../../l10n/app_localizations.dart';
import '../application/scan_service.dart';
import 'page_editor_screen.dart';
import 'quad_painter.dart';

/// What the review screen hands back: the edited list, and whether the user
/// pressed Save.
class CaptureReview {
  const CaptureReview(this.captures, {this.save = false});
  final List<Capture> captures;
  final bool save;
}

/// Shows the captures of the current scan that are not saved yet, each with
/// the corners it will be cropped to, so nothing is cropped unseen. The user
/// can adjust a crop in the editor, reorder, delete, or save. Files are not
/// touched here: the scanner deletes the ones that were removed.
class CaptureReviewScreen extends StatefulWidget {
  const CaptureReviewScreen({super.key, required this.captures, required this.defaultFilter});
  final List<Capture> captures;
  final ScanFilter defaultFilter;

  @override
  State<CaptureReviewScreen> createState() => _CaptureReviewScreenState();
}

class _CaptureReviewScreenState extends State<CaptureReviewScreen> {
  late final List<Capture> _items = List.of(widget.captures);

  void _close({bool save = false}) => Navigator.of(context).pop(CaptureReview(_items, save: save));

  Future<void> _edit(int i) async {
    final c = _items[i];
    final recipe = await Navigator.of(context).push<EditRecipe>(MaterialPageRoute(
        builder: (_) => PageEditorScreen.capture(capture: c, captureRecipe: c.recipeFor(widget.defaultFilter))));
    if (recipe == null || !mounted) return;
    setState(() => _items[i] = c.withRecipe(recipe));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('${t.reviewCaptures} (${_items.length})'),
          actions: [
            FilledButton(onPressed: _items.isEmpty ? null : () => _close(save: true), child: Text(t.save)),
            const SizedBox(width: 8),
          ],
        ),
        body: Column(children: [
          Padding(padding: const EdgeInsets.all(16), child: Text(t.reviewCapturesHint)),
          Expanded(
            child: ReorderableListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: _items.length,
              onReorderItem: (from, to) => setState(() => _items.insert(to, _items.removeAt(from))),
              itemBuilder: (context, i) {
                final c = _items[i];
                final crop = c.recipeFor(widget.defaultFilter).crop;
                return Padding(
                  key: ObjectKey(c),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _edit(i),
                      child: SizedBox(
                        height: 200,
                        child: Row(children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: _CropPreview(path: c.path, crop: crop, color: scheme.primary),
                            ),
                          ),
                          Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text('${i + 1}', style: Theme.of(context).textTheme.titleMedium),
                            if (crop == Quad.full)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Chip(label: Text(t.noCrop), visualDensity: VisualDensity.compact),
                              ),
                            IconButton(icon: const Icon(Icons.crop), tooltip: t.editPage, onPressed: () => _edit(i)),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              tooltip: t.delete,
                              onPressed: () => setState(() => _items.removeAt(i)),
                            ),
                          ]),
                          const SizedBox(width: 8),
                        ]),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// The original photo with the crop corners drawn on it.
class _CropPreview extends StatefulWidget {
  const _CropPreview({required this.path, required this.crop, required this.color});
  final String path;
  final Quad crop;
  final Color color;

  @override
  State<_CropPreview> createState() => _CropPreviewState();
}

class _CropPreviewState extends State<_CropPreview> {
  late final Future<Size> _size = _orientedSize(widget.path);

  /// Oriented aspect of the photo, decoded at tiny size.
  static Future<Size> _orientedSize(String path) async {
    final buffer = await ui.ImmutableBuffer.fromFilePath(path);
    final codec = await ui.instantiateImageCodecFromBuffer(buffer, targetWidth: 64);
    final frame = await codec.getNextFrame();
    final size = Size(frame.image.width.toDouble(), frame.image.height.toDouble());
    frame.image.dispose();
    codec.dispose();
    return size;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Size>(
        future: _size,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return Center(
            child: AspectRatio(
              aspectRatio: snap.data!.width / snap.data!.height,
              child: Stack(fit: StackFit.expand, children: [
                Image.file(File(widget.path), fit: BoxFit.fill, cacheWidth: 480),
                if (widget.crop != Quad.full)
                  CustomPaint(painter: QuadPainter(quad: widget.crop, color: widget.color, handles: true, outlined: true)),
              ]),
            ),
          );
        },
      );
}
