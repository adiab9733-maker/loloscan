import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import 'package:image/image.dart' as img;

import '../../core/pdf/page_layout.dart';
import '../../core/pdf/pdf_builder.dart';
import '../../core/pdf/pdf_toolkit.dart';
import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/common.dart';
import '../ai/ai_service.dart';
import '../ocr/ocr_model_manager.dart';
import '../ocr/ocr_service.dart';
import '../scanner/application/scan_service.dart';

enum ToolId {
  merge, split, compress, protect, unlock, pdfToImages, imagesToPdf, ocr, qr,
  sign, watermark, idPhoto, pdfToWord, wordToPdf, aiChat,
}

class ToolDef {
  const ToolDef(this.id, this.icon, {this.offline = true, this.available = true});
  final ToolId id;
  final IconData icon;
  final bool offline;

  /// False for tools scheduled in a later phase (see docs/FEATURES.md). They
  /// stay visible so the catalogue is complete, but say so honestly.
  final bool available;
}

const allTools = <ToolDef>[
  ToolDef(ToolId.merge, Icons.merge_type),
  ToolDef(ToolId.split, Icons.call_split),
  ToolDef(ToolId.compress, Icons.compress),
  ToolDef(ToolId.protect, Icons.lock_outline),
  ToolDef(ToolId.unlock, Icons.lock_open_outlined),
  ToolDef(ToolId.pdfToImages, Icons.image_outlined),
  ToolDef(ToolId.imagesToPdf, Icons.picture_as_pdf_outlined),
  ToolDef(ToolId.ocr, Icons.text_snippet_outlined),
  ToolDef(ToolId.qr, Icons.qr_code_2),
  ToolDef(ToolId.sign, Icons.draw_outlined, available: false),
  ToolDef(ToolId.watermark, Icons.water_drop_outlined, available: false),
  ToolDef(ToolId.idPhoto, Icons.portrait_outlined, available: false),
  ToolDef(ToolId.pdfToWord, Icons.description_outlined, offline: false),
  ToolDef(ToolId.wordToPdf, Icons.article_outlined, offline: false),
  ToolDef(ToolId.aiChat, Icons.auto_awesome, offline: false),
];

final popularTools = allTools.where((t) => const {
      ToolId.merge, ToolId.compress, ToolId.imagesToPdf, ToolId.ocr,
      ToolId.protect, ToolId.pdfToImages, ToolId.split, ToolId.pdfToWord,
    }.contains(t.id)).toList();

String toolLabel(AppLocalizations t, ToolId id) => switch (id) {
      ToolId.merge => t.toolMerge,
      ToolId.split => t.toolSplit,
      ToolId.compress => t.toolCompress,
      ToolId.protect => t.toolProtect,
      ToolId.unlock => t.toolUnlock,
      ToolId.pdfToImages => t.toolPdfToImages,
      ToolId.imagesToPdf => t.toolImagesToPdf,
      ToolId.ocr => t.toolOcr,
      ToolId.qr => t.toolQr,
      ToolId.sign => t.toolSign,
      ToolId.watermark => t.toolWatermark,
      ToolId.idPhoto => t.toolIdPhoto,
      ToolId.pdfToWord => t.toolPdfToWord,
      ToolId.wordToPdf => t.toolWordToPdf,
      ToolId.aiChat => t.toolAiChat,
    };

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.navTools)),
      body: GridView.extent(
        maxCrossAxisExtent: 130,
        padding: const EdgeInsets.all(16),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.9,
        children: [for (final tool in allTools) ToolTile(tool: tool)],
      ),
    );
  }
}

class ToolTile extends ConsumerWidget {
  const ToolTile({super.key, required this.tool, this.compact = false});
  final ToolDef tool;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openTool(context, ref, tool.id),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(tool.icon, color: tool.available ? scheme.primary : scheme.outline, size: compact ? 24 : 30),
            const SizedBox(height: 6),
            Text(toolLabel(t, tool.id), textAlign: TextAlign.center, maxLines: 2, style: Theme.of(context).textTheme.labelSmall),
            if (!compact) ...[
              const SizedBox(height: 4),
              Text(tool.offline ? t.offline : t.needsCloud,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tool.offline ? scheme.tertiary : scheme.error, fontSize: 10)),
            ],
          ]),
        ),
      ),
    );
  }
}

Future<List<String>> _pickPdfs({bool multiple = false}) async {
  if (multiple) {
    final r = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf']);
    return r.map((f) => f.path).whereType<String>().toList();
  }
  final one = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf']);
  return [?one?.path];
}

Future<void> _shareOutputs(WidgetRef ref, List<(String, List<int>)> outputs) async {
  final dir = ref.read(appStorageProvider).exports.path;
  final files = <XFile>[];
  for (final (name, bytes) in outputs) {
    final path = p.join(dir, name);
    await File(path).writeAsBytes(bytes, flush: true);
    files.add(XFile(path));
  }
  await SharePlus.instance.share(ShareParams(files: files));
}

Future<void> openTool(BuildContext context, WidgetRef ref, ToolId id) async {
  final t = AppLocalizations.of(context);
  const kit = PdfToolkit();
  final def = allTools.firstWhere((d) => d.id == id);
  if (!def.available) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${toolLabel(t, id)}: planned for the next phase (docs/FEATURES.md)')));
    return;
  }
  switch (id) {
    case ToolId.qr:
      context.push(Routes.qr);
    case ToolId.merge:
      final files = await _pickPdfs(multiple: true);
      if (files.length < 2 || !context.mounted) return;
      await runWithProgress(context, t.processing, () async {
        final bytes = await kit.merge([for (final f in files) await File(f).readAsBytes()]);
        await _shareOutputs(ref, [('merged.pdf', bytes)]);
      });
    case ToolId.split:
      final files = await _pickPdfs();
      if (files.isEmpty || !context.mounted) return;
      final data = await File(files.first).readAsBytes();
      final n = await kit.pageCount(data);
      if (!context.mounted) return;
      final spec = await promptText(context, title: '${t.toolSplit} (1-$n), e.g. 1-3, 4-$n');
      if (spec == null || !context.mounted) return;
      final ranges = <(int, int)>[];
      for (final part in spec.split(',')) {
        final m = RegExp(r'^\s*(\d+)\s*(?:-\s*(\d+))?\s*$').firstMatch(part);
        if (m == null) continue;
        final a = int.parse(m[1]!) - 1, b = int.parse(m[2] ?? m[1]!) - 1;
        if (a >= 0 && b < n && a <= b) ranges.add((a, b));
      }
      if (ranges.isEmpty) return;
      await runWithProgress(context, t.processing, () async {
        final parts = await kit.split(data, ranges);
        await _shareOutputs(ref, [for (var i = 0; i < parts.length; i++) ('part_${i + 1}.pdf', parts[i])]);
      });
    case ToolId.compress:
      final files = await _pickPdfs();
      if (files.isEmpty || !context.mounted) return;
      final data = await File(files.first).readAsBytes();
      if (!context.mounted) return;
      final level = await showModalBottomSheet<CompressionLevel>(
        context: context,
        builder: (ctx) => FutureBuilder<List<int>>(
          future: Future.wait(CompressionLevel.values.map((l) => kit.estimateCompressedSize(data, l))),
          builder: (ctx, snap) => ListView(shrinkWrap: true, children: [
            for (final l in CompressionLevel.values)
              ListTile(
                title: Text(l.name),
                subtitle: Text(snap.hasData
                    ? '${formatBytes(data.length)} → ~${formatBytes(snap.data![l.index])}${l.dpi != null ? ' · ${l.dpi} dpi (pages become images)' : ''}'
                    : t.processing),
                onTap: () => Navigator.pop(ctx, l),
              ),
          ]),
        ),
      );
      if (level == null || !context.mounted) return;
      await runWithProgress(context, t.processing, () async {
        await _shareOutputs(ref, [('compressed.pdf', await kit.compress(data, level))]);
      });
    case ToolId.protect:
      final files = await _pickPdfs();
      if (files.isEmpty || !context.mounted) return;
      final pw = await promptText(context, title: t.password, obscure: true);
      if (pw == null || pw.isEmpty || !context.mounted) return;
      await runWithProgress(context, t.processing, () async {
        // Re-render through the builder so the AES-256 handler applies.
        final data = await File(files.first).readAsBytes();
        final images = await kit.toImages(data, dpi: 200, jpegQuality: 90);
        final svcDir = ref.read(appStorageProvider).exports.path;
        final out = await protectImages(images, pw);
        final path = p.join(svcDir, 'protected.pdf');
        await File(path).writeAsBytes(out);
        await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
      });
    case ToolId.unlock:
      final files = await _pickPdfs();
      if (files.isEmpty || !context.mounted) return;
      final pw = await promptText(context, title: t.pdfPasswordRequired, obscure: true);
      if (pw == null || !context.mounted) return;
      await runWithProgress(context, t.processing, () async {
        await _shareOutputs(ref, [('unlocked.pdf', await kit.unlock(await File(files.first).readAsBytes(), pw))]);
      });
    case ToolId.pdfToImages:
      final files = await _pickPdfs();
      if (files.isEmpty || !context.mounted) return;
      await runWithProgress(context, t.processing, () async {
        final imgs = await kit.toImages(await File(files.first).readAsBytes(), dpi: 200);
        await _shareOutputs(ref, [for (var i = 0; i < imgs.length; i++) ('page_${i + 1}.jpg', imgs[i])]);
      });
    case ToolId.imagesToPdf:
      final picked = await ImagePicker().pickMultiImage(requestFullMetadata: false);
      if (picked.isEmpty || !context.mounted) return;
      final doc = await runWithProgress(
          context, t.processing, () => ref.read(scanServiceProvider).importImages(picked.map((f) => f.path).toList()));
      ref.read(libraryRevisionProvider.notifier).bump();
      if (doc != null && context.mounted) context.push(Routes.document(doc.id));
    case ToolId.ocr:
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery, requestFullMetadata: false);
      if (picked == null || !context.mounted) return;
      final r = await runWithProgress(context, t.processing, () => ref.read(ocrServiceProvider).recognize(picked.path, languages: ref.read(ocrLanguagesProvider)));
      if (r == null || !context.mounted) return;
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(child: SelectableText(r.text.isEmpty ? '—' : r.text)),
        ),
      );
    case ToolId.pdfToWord || ToolId.wordToPdf || ToolId.aiChat:
      await openCloudTool(context, ref, id);
    case ToolId.sign || ToolId.watermark || ToolId.idPhoto:
      break;
  }
}

/// Offline protection for an existing PDF: pages are re-rendered at 200 dpi
/// and re-packed with AES-256. Text becomes image (run OCR to restore a text
/// layer). The backend `/pdf/protect` endpoint does lossless protection.
Future<List<int>> protectImages(List<List<int>> jpegs, String password) async {
  final pages = <PdfSourcePage>[];
  for (final j in jpegs) {
    final bytes = Uint8List.fromList(j);
    final info = img.findDecoderForData(bytes)?.startDecode(bytes);
    pages.add(PdfSourcePage(jpeg: bytes, width: info?.width ?? 1000, height: info?.height ?? 1414));
  }
  return PdfBuilder().build(pages, ExportOptions(paper: PaperSize.auto, userPassword: password, searchable: false));
}
