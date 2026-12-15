import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/providers.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../ocr/ocr_model_manager.dart';
import '../../ocr/ocr_service.dart';
import '../../scanner/application/scan_service.dart';
import '../../scanner/domain/scan_mode.dart';
import '../domain/models.dart';
import 'export_sheet.dart';
import 'library_providers.dart';

class DocumentDetailScreen extends ConsumerWidget {
  const DocumentDetailScreen({super.key, required this.documentId});
  final String documentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final doc = ref.watch(documentProvider(documentId));
    final pages = ref.watch(pagesProvider(documentId));
    if (doc == null) return const Scaffold(body: SizedBox());
    final repo = ref.read(documentRepositoryProvider);
    void bump() => ref.read(libraryRevisionProvider.notifier).bump();

    Future<void> export() async {
      final opts = await showExportSheet(context, ref, documentId);
      if (opts == null || !context.mounted) return;
      final path = await runWithProgress(context, t.processing, () => ref.read(scanServiceProvider).exportPdf(documentId, opts.$1));
      if (path == null) return;
      if (opts.$2 == ExportTarget.print) {
        final bytes = await File(path).readAsBytes();
        await Printing.layoutPdf(onLayout: (_) async => bytes, name: doc.title);
      } else {
        await SharePlus.instance.share(ShareParams(files: [XFile(path)], subject: doc.title, text: t.shareMessage));
      }
    }

    Future<void> ocrAll() async {
      final ocr = ref.read(ocrServiceProvider);
      final langs = ref.read(ocrLanguagesProvider);
      await runWithProgress(context, t.processing, () async {
        for (final p in pages) {
          final r = await ocr.recognize(p.renderedPath ?? p.originalPath, languages: langs);
          repo.saveOcr(p.id, r);
        }
      });
      bump();
      if (context.mounted) _showText(context, ref.read(documentRepositoryProvider).pages(documentId));
    }

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () async {
            final name = await promptText(context, title: t.rename, initial: doc.title);
            if (name != null && name.trim().isNotEmpty) {
              repo.rename(doc.id, name);
              bump();
            }
          },
          child: Text(doc.title, overflow: TextOverflow.ellipsis),
        ),
        actions: [
          IconButton(
            icon: Icon(doc.favorite ? Icons.star : Icons.star_outline),
            onPressed: () {
              repo.setFavorite(doc.id, !doc.favorite);
              bump();
            },
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              switch (v) {
                case 'ocr':
                  await ocrAll();
                case 'images':
                  final files = await ref.read(scanServiceProvider).exportImages(doc.id);
                  await SharePlus.instance.share(ShareParams(files: files.map(XFile.new).toList()));
                case 'tag':
                  final tag = await promptText(context, title: 'Tag');
                  if (tag != null) {
                    repo.addTag(doc.id, tag);
                    bump();
                  }
                case 'duplicate':
                  final storage = ref.read(appStorageProvider);
                  final copy = repo.duplicate(doc.id, copyFile: (path) {
                    final dest = '${storage.originals.path}/${DateTime.now().microsecondsSinceEpoch}_${path.split('/').last}';
                    File(path).copySync(dest);
                    return dest;
                  });
                  bump();
                  if (context.mounted) context.pushReplacement(Routes.document(copy.id));
                case 'delete':
                  repo.trash([doc.id]);
                  bump();
                  if (context.mounted) context.pop();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'ocr', child: ListTile(leading: const Icon(Icons.text_snippet_outlined), title: Text(t.toolOcr))),
              PopupMenuItem(value: 'images', child: ListTile(leading: const Icon(Icons.image_outlined), title: Text(t.toolPdfToImages))),
              const PopupMenuItem(value: 'tag', child: ListTile(leading: Icon(Icons.sell_outlined), title: Text('Tag'))),
              PopupMenuItem(value: 'duplicate', child: ListTile(leading: const Icon(Icons.copy_all_outlined), title: Text(t.duplicate))),
              PopupMenuItem(value: 'delete', child: ListTile(leading: const Icon(Icons.delete_outline), title: Text(t.delete))),
            ],
          ),
        ],
      ),
      body: Column(children: [
        if (doc.tags.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
              for (final tag in doc.tags)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: InputChip(label: Text(tag), onDeleted: () {
                    repo.removeTag(doc.id, tag);
                    bump();
                  }),
                ),
            ]),
          ),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: pages.length,
            onReorderItem: (from, to) {
              final ids = pages.map((p) => p.id).toList();
              ids.insert(to, ids.removeAt(from));
              repo.reorderPages(doc.id, ids);
              bump();
            },
            itemBuilder: (context, i) {
              final p = pages[i];
              return Padding(
                key: ValueKey(p.id),
                padding: const EdgeInsets.only(bottom: 16),
                child: _PageTile(
                  page: p,
                  index: i,
                  onEdit: () => context.push(Routes.editPage(doc.id, p.id)),
                  onDelete: () async {
                    await ref.read(scanServiceProvider).deleteFiles(repo.deletePage(p.id));
                    bump();
                  },
                  onDuplicate: () async {
                    await ref.read(scanServiceProvider).addCapture(
                        doc.id, Capture(path: p.originalPath, recipe: p.recipe), ScanMode.document,
                        position: i + 1);
                    bump();
                  },
                ),
              );
            },
          ),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.push('${Routes.scan}?append=${doc.id}'),
                icon: const Icon(Icons.add_a_photo_outlined),
                label: Text(t.navScan),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: FilledButton.icon(onPressed: export, icon: const Icon(Icons.ios_share), label: Text(t.export))),
          ]),
        ),
      ),
    );
  }

  static void _showText(BuildContext context, List<DocPage> pages) {
    final text = pages.map((p) => p.ocr?.text ?? '').where((s) => s.isNotEmpty).join('\n\n— — —\n\n');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (_, sc) => ListView(controller: sc, padding: const EdgeInsets.all(20), children: [
          Row(children: [
            const Spacer(),
            IconButton(icon: const Icon(Icons.share), onPressed: () => SharePlus.instance.share(ShareParams(text: text))),
          ]),
          SelectableText(text),
        ]),
      ),
    );
  }
}

class _PageTile extends StatelessWidget {
  const _PageTile({required this.page, required this.index, required this.onEdit, required this.onDelete, required this.onDuplicate});
  final DocPage page;
  final int index;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onDuplicate;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final aspect = (page.width ?? 210) / (page.height ?? 297);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        InkWell(
          onTap: onEdit,
          child: AspectRatio(aspectRatio: aspect, child: FileThumb(page.renderedPath ?? page.thumbPath, fit: BoxFit.contain, radius: 0)),
        ),
        Row(children: [
          const SizedBox(width: 16),
          Text('${index + 1}', style: Theme.of(context).textTheme.labelLarge),
          if (page.ocr != null) ...[const SizedBox(width: 8), const Icon(Icons.text_fields, size: 16)],
          const Spacer(),
          IconButton(tooltip: t.crop, icon: const Icon(Icons.edit_outlined), onPressed: onEdit),
          IconButton(tooltip: t.duplicate, icon: const Icon(Icons.copy_outlined), onPressed: onDuplicate),
          IconButton(tooltip: t.delete, icon: const Icon(Icons.delete_outline), onPressed: onDelete),
        ]),
      ]),
    );
  }
}
