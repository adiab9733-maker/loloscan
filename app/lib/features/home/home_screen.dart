import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/common.dart';
import '../documents/domain/models.dart';
import '../documents/presentation/library_providers.dart';
import '../scanner/application/scan_service.dart';
import '../splash/brand_mark.dart';
import '../tools/tools_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _offerSessionRecovery();
      // Remove files left behind by crashes or discarded scans (only ones
      // nothing refers to and older than a day). Never blocks the UI.
      unawaited(ref.read(scanServiceProvider).cleanOrphans().then((_) {}, onError: (_) {}));
    });
  }

  /// If the app was killed mid-scan, offer to resume with the saved captures.
  Future<void> _offerSessionRecovery() async {
    final pending = ref.read(documentRepositoryProvider).pendingScanSession();
    // A failed save is shown in the banner instead, with its own Resume.
    if (pending == null || !mounted || ref.read(scanErrorProvider) != null) return;
    final t = AppLocalizations.of(context);
    final resume = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.recoverSessionTitle),
        content: Text(t.recoverSessionBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t.discard)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t.resume)),
        ],
      ),
    );
    if (!mounted) return;
    if (resume == true) {
      context.push('${Routes.scan}?mode=${pending['mode']}&resume=${pending['id']}');
    } else {
      ref.read(documentRepositoryProvider).clearScanSession(pending['id'] as String);
    }
  }

  Future<void> _importImages() async {
    final files = await ImagePicker().pickMultiImage(requestFullMetadata: false);
    if (files.isEmpty || !mounted) return;
    final t = AppLocalizations.of(context);
    final doc = await runWithProgress(
        context, t.processing, () => ref.read(scanServiceProvider).importImages(files.map((f) => f.path).toList()));
    if (doc == null || !mounted) return;
    ref.read(libraryRevisionProvider.notifier).bump();
    context.push(Routes.document(doc.id));
  }

  Future<void> _importFiles() async {
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'heic', 'webp', 'tif', 'tiff'],
    );
    if (res.isEmpty || !mounted) return;
    final t = AppLocalizations.of(context);
    final svc = ref.read(scanServiceProvider);
    final paths = res.map((f) => f.path).whereType<String>().toList();
    final pdfs = paths.where((p) => p.toLowerCase().endsWith('.pdf')).toList();
    final images = paths.where((p) => !p.toLowerCase().endsWith('.pdf')).toList();
    Document? last;
    await runWithProgress(context, t.processing, () async {
      for (final p in pdfs) {
        last = await svc.importPdf(p);
      }
      if (images.isNotEmpty) last = await svc.importImages(images);
    });
    ref.read(libraryRevisionProvider.notifier).bump();
    if (last != null && mounted) context.push(Routes.document(last!.id));
  }

  Future<void> _createFolder() async {
    final t = AppLocalizations.of(context);
    final name = await promptText(context, title: t.createFolder);
    if (name == null || name.trim().isEmpty) return;
    ref.read(documentRepositoryProvider).createFolder(name);
    ref.read(libraryRevisionProvider.notifier).bump();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final recent = ref.watch(recentDocumentsProvider);
    final favorites = ref.watch(favoriteDocumentsProvider);
    final stats = ref.watch(storageStatsProvider);
    final scheme = Theme.of(context).colorScheme;
    final scanError = ref.watch(scanErrorProvider);

    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar.large(
          title: Localizations.localeOf(context).languageCode == 'ar'
              ? Text(t.appName, style: const TextStyle(fontWeight: FontWeight.w800))
              : BrandWordmark(size: 30, onDark: Theme.of(context).brightness == Brightness.dark),
          actions: [
            IconButton(icon: const Icon(Icons.qr_code_scanner), onPressed: () => context.push(Routes.qr)),
            IconButton(icon: const Icon(Icons.search), onPressed: () => context.go(Routes.documents)),
          ],
        ),
        if (scanError != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Card(
                color: scheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Icons.error_outline, color: scheme.onErrorContainer),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(t.scanSaveFailed(scanError.message),
                            style: TextStyle(color: scheme.onErrorContainer)),
                      ),
                    ]),
                    OverflowBar(alignment: MainAxisAlignment.end, children: [
                      TextButton(
                        onPressed: () => ref.read(scanErrorProvider.notifier).clear(),
                        child: Text(MaterialLocalizations.of(context).closeButtonLabel),
                      ),
                      FilledButton(
                        onPressed: () {
                          ref.read(scanErrorProvider.notifier).clear();
                          context.push('${Routes.scan}?mode=${scanError.mode}&resume=${scanError.sessionId}'
                              '${scanError.appendTo == null ? '' : '&append=${scanError.appendTo}'}');
                        },
                        child: Text(t.resume),
                      ),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(child: _QuickAction(icon: Icons.document_scanner, label: t.quickScan, primary: true, onTap: () => context.push(Routes.scan))),
              const SizedBox(width: 8),
              Expanded(child: _QuickAction(icon: Icons.photo_library_outlined, label: t.importImages, onTap: _importImages)),
              const SizedBox(width: 8),
              Expanded(child: _QuickAction(icon: Icons.upload_file, label: t.importFiles, onTap: _importFiles)),
              const SizedBox(width: 8),
              Expanded(child: _QuickAction(icon: Icons.create_new_folder_outlined, label: t.createFolder, onTap: _createFolder)),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Card(
              child: ListTile(
                leading: const Icon(Icons.move_down),
                title: Text(t.importFromCamScanner),
                subtitle: Text(t.importFromCamScannerHomeBody),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(Routes.migrate),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(child: SectionHeader(t.recentDocuments, action: TextButton(onPressed: () => context.go(Routes.documents), child: Text(t.allDocuments)))),
        SliverToBoxAdapter(
          child: recent.isEmpty
              ? EmptyState(icon: Icons.document_scanner_outlined, title: t.emptyDocumentsTitle, body: t.emptyDocumentsBody)
              : _DocStrip(docs: recent),
        ),
        if (favorites.isNotEmpty) ...[
          SliverToBoxAdapter(child: SectionHeader(t.favoriteDocuments)),
          SliverToBoxAdapter(child: _DocStrip(docs: favorites)),
        ],
        SliverToBoxAdapter(child: SectionHeader(t.popularTools)),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverGrid.count(
            crossAxisCount: MediaQuery.sizeOf(context).width > 700 ? 8 : 4,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.85,
            children: [for (final tool in popularTools) ToolTile(tool: tool, compact: true)],
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Card(
              color: scheme.tertiaryContainer,
              child: ListTile(
                leading: Icon(Icons.auto_awesome, color: scheme.onTertiaryContainer),
                title: Text(t.aiAssistant),
                subtitle: Text(t.featureNeedsCloud, maxLines: 2),
                onTap: () => openTool(context, ref, ToolId.aiChat),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: ListTile(
                leading: const Icon(Icons.storage_outlined),
                title: Text(t.storage),
                subtitle: Text(t.storageSummary(stats.documents, stats.pages, formatBytes(stats.bytes))),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap, this.primary = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: primary ? scheme.primary : scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
          child: Column(children: [
            Icon(icon, color: primary ? scheme.onPrimary : scheme.primary),
            const SizedBox(height: 6),
            Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(color: primary ? scheme.onPrimary : null)),
          ]),
        ),
      ),
    );
  }
}

class _DocStrip extends StatelessWidget {
  const _DocStrip({required this.docs});
  final List<Document> docs;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SizedBox(
      height: 200,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: docs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final d = docs[i];
          return SizedBox(
            width: 120,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.push(Routes.document(d.id)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: SizedBox(width: 120, child: FileThumb(d.coverThumb))),
                const SizedBox(height: 6),
                Text(d.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
                Text(t.pagesCount(d.pageCount), style: Theme.of(context).textTheme.labelSmall),
              ]),
            ),
          );
        },
      ),
    );
  }
}
