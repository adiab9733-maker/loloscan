import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../core/migration/file_kind.dart';
import '../../../core/migration/import_plan.dart';
import '../../../core/migration/source_apps.dart';
import '../../../core/platform/files_bridge.dart';
import '../../../core/providers.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/app_localizations.dart';
import '../application/migration_providers.dart';
import '../data/migration_store.dart';

String formatBytes(int b) {
  if (b < 1024) return '$b B';
  const u = ['KB', 'MB', 'GB', 'TB'];
  var v = b / 1024;
  var i = 0;
  while (v >= 1024 && i < u.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(v < 10 ? 1 : 0)} ${u[i]}';
}

enum _Stage { select, analyzing, review }

/// Steps 1–11 of the migration wizard: pick sources, analyse (types, SHA-256
/// duplicates, page and size totals), review and choose options, start.
/// Running, verification and the report live in [MigrationJobScreen].
class MigrationWizardScreen extends ConsumerStatefulWidget {
  const MigrationWizardScreen({super.key, required this.source, required this.mode, this.initial = const []});
  final String source;
  final String mode;
  final List<ImportSourceEntry> initial;

  @override
  ConsumerState<MigrationWizardScreen> createState() => _MigrationWizardScreenState();
}

class _MigrationWizardScreenState extends ConsumerState<MigrationWizardScreen> {
  final _tag = const Uuid().v4();
  final _entries = <ImportSourceEntry>[];
  _Stage _stage = _Stage.select;
  PlanProgress? _planProgress;
  ImportPlan? _plan;
  final _deselected = <String>{};
  final _importAnyway = <String>{};
  int? _free;
  bool _cancelPlan = false;
  bool _copying = false;

  // Options
  String? _destFolder;
  bool _preserve = true;
  bool _group = false;
  DuplicatePolicy _dupPolicy = DuplicatePolicy.skip;

  @override
  void initState() {
    super.initState();
    _entries.addAll(widget.initial);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_entries.isNotEmpty) return;
      if (widget.mode == 'folder') _pickFolder();
      if (widget.mode == 'files') _pickFiles();
      if (widget.mode == 'shared') _takeShared();
    });
  }

  Future<void> _pickFiles() async {
    final res = await FilePicker.pickFiles(type: FileType.any);
    if (res.isEmpty) return;
    setState(() {
      for (final f in res) {
        if (f.path != null) _entries.add(ImportSourceEntry(path: f.path!, relPath: f.name));
      }
    });
  }

  Future<void> _pickFolder() async {
    final bridge = FilesBridge.instance;
    if (!bridge.supported) {
      // Desktop/iOS fallback: a real file-system path (non-Android only).
      final uri = await FilePicker.pickDirectory();
      final dir = uri == null || uri.scheme != 'file' ? null : uri.toFilePath();
      if (dir != null) setState(() => _entries.add(ImportSourceEntry(path: dir, relPath: p.basename(dir))));
      return;
    }
    final hint = widget.source == 'camScanner' ? 'Documents/CamScanner' : null;
    final picked = await bridge.pickFolder(hint: hint);
    if (picked == null) return;
    setState(() => _copying = true);
    try {
      final staging = ref.read(migrationServiceProvider).staging(_tag);
      final dest = Directory(p.join(staging.path, 'tree_${DateTime.now().millisecondsSinceEpoch}'))..createSync();
      final files = await bridge.copyFolder(picked.uri, dest);
      setState(() => _entries.addAll(files));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  Future<void> _takeShared() async {
    final files = await FilesBridge.instance.takeSharedFiles();
    setState(() => _entries.addAll(files));
  }

  Future<void> _analyze() async {
    setState(() {
      _stage = _Stage.analyzing;
      _cancelPlan = false;
    });
    final svc = ref.read(migrationServiceProvider);
    final plan = await svc.planner(svc.staging(_tag)).plan(
          _entries,
          onProgress: (pr) {
            if (mounted) setState(() => _planProgress = pr);
          },
          isCancelled: () => _cancelPlan,
        );
    final free = await FilesBridge.instance.freeBytes(ref.read(appStorageProvider).root.path);
    if (!mounted) return;
    if (_cancelPlan) {
      setState(() => _stage = _Stage.select);
      return;
    }
    setState(() {
      _plan = plan;
      _free = free;
      _stage = _Stage.review;
    });
  }

  List<ImportCandidate> get _selected => _plan!.items.where((c) => !_deselected.contains(c.relPath)).toList();

  Future<void> _start() async {
    final t = AppLocalizations.of(context);
    final items = _selected;
    if (items.isEmpty) return;
    final opts = MigrationOptions(
      destinationFolderId: _destFolder,
      preserveHierarchy: _preserve,
      groupImagesByFolder: _group,
      duplicatePolicy: _dupPolicy,
    );
    final svc = ref.read(migrationServiceProvider);
    final jobId = svc.store.createJob(widget.source, opts, ImportPlan(items, _plan!.skipped));
    for (final it in svc.store.items(jobId)) {
      if (_importAnyway.contains(it.relPath)) svc.store.setDecision(it.id, 'keep_both');
    }
    final need = items.fold<int>(0, (a, c) => a + c.size) * 2;
    if (_free != null && _free! < need) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.lowStorageWarning(formatBytes(need)))));
    }
    unawaited(svc.run(jobId, sourceApp: widget.source));
    if (mounted) context.pushReplacement(Routes.migrationJob(jobId));
  }

  @override
  void dispose() {
    _cancelPlan = true;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final title = SourceApp.values.asNameMap()[widget.source] == SourceApp.camScanner
        ? t.importFromCamScanner
        : t.migrationWizard;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: switch (_stage) {
        _Stage.select => _buildSelect(t),
        _Stage.analyzing => _buildAnalyzing(t),
        _Stage.review => _buildReview(t),
      },
    );
  }

  Widget _buildSelect(AppLocalizations t) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.tonalIcon(onPressed: _copying ? null : _pickFiles, icon: const Icon(Icons.file_open_outlined), label: Text(t.chooseFiles)),
            FilledButton.tonalIcon(onPressed: _copying ? null : _pickFolder, icon: const Icon(Icons.folder_open), label: Text(t.chooseFolder)),
            if (FilesBridge.instance.supported)
              OutlinedButton.icon(onPressed: _takeShared, icon: const Icon(Icons.share), label: Text(t.sharedFiles)),
          ]),
        ),
        if (_copying) ...[const LinearProgressIndicator(), Padding(padding: const EdgeInsets.all(8), child: Text(t.copyingFolder))],
        Expanded(
          child: _entries.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(t.selectSourcesHint, textAlign: TextAlign.center)))
              : ListView.builder(
                  itemCount: _entries.length,
                  itemBuilder: (_, i) => ListTile(
                    dense: true,
                    leading: Icon(FileSystemEntity.isDirectorySync(_entries[i].path) ? Icons.folder : Icons.insert_drive_file_outlined),
                    title: Text(_entries[i].relPath, maxLines: 2, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _entries.removeAt(i))),
                  ),
                ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _entries.isEmpty || _copying ? null : _analyze,
                child: Text(t.analyzeFiles(_entries.length)),
              ),
            ),
          ),
        ),
      ]);

  Widget _buildAnalyzing(AppLocalizations t) {
    final pr = _planProgress;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t.analyzing, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          LinearProgressIndicator(value: pr == null || pr.total == 0 ? null : pr.done / pr.total),
          const SizedBox(height: 8),
          if (pr != null) Text('${pr.done} / ${pr.total}\n${pr.current}', textAlign: TextAlign.center, maxLines: 3),
          const SizedBox(height: 16),
          TextButton(onPressed: () => setState(() => _cancelPlan = true), child: Text(t.cancel)),
        ]),
      ),
    );
  }

  Widget _buildReview(AppLocalizations t) {
    final plan = _plan!;
    final sel = _selected;
    final opts = MigrationOptions(groupImagesByFolder: _group);
    final docs = sel.map((c) => groupKeyFor(c, opts)).toSet().length;
    final pages = sel.fold<int>(0, (a, c) => a + c.pages);
    final bytes = sel.fold<int>(0, (a, c) => a + c.size);
    final dups = plan.items.where((c) => c.duplicate != DuplicateKind.none).toList();
    final folders = ref.read(documentRepositoryProvider).folders();
    final lowSpace = _free != null && _free! < bytes * 2;

    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                _Stat(label: t.documentsLabel, value: '$docs'),
                _Stat(label: t.pagesLabel, value: '$pages'),
                _Stat(label: t.sizeLabel, value: formatBytes(bytes)),
                _Stat(label: t.duplicatesLabel, value: '${dups.length}'),
              ]),
            ),
          ),
          if (_free != null)
            ListTile(
              leading: Icon(lowSpace ? Icons.warning_amber : Icons.sd_storage_outlined,
                  color: lowSpace ? Theme.of(context).colorScheme.error : null),
              title: Text(t.freeSpace(formatBytes(_free!))),
              subtitle: lowSpace ? Text(t.lowStorageWarning(formatBytes(bytes * 2))) : null,
            ),
          if (plan.encryptedCount > 0)
            ListTile(leading: const Icon(Icons.lock_outline), title: Text(t.passwordProtectedFound(plan.encryptedCount))),
          if (dups.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(t.duplicatesLabel, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<DuplicatePolicy>(
              segments: [
                ButtonSegment(value: DuplicatePolicy.skip, label: Text(t.skipDuplicates)),
                ButtonSegment(value: DuplicatePolicy.keepBoth, label: Text(t.keepBoth)),
              ],
              selected: {_dupPolicy},
              onSelectionChanged: (v) => setState(() => _dupPolicy = v.first),
            ),
            for (final d in dups.take(50))
              CheckboxListTile(
                dense: true,
                value: _importAnyway.contains(d.relPath) || _dupPolicy == DuplicatePolicy.keepBoth,
                onChanged: _dupPolicy == DuplicatePolicy.keepBoth
                    ? null
                    : (v) => setState(() => v! ? _importAnyway.add(d.relPath) : _importAnyway.remove(d.relPath)),
                title: Text(d.relPath, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(d.duplicate == DuplicateKind.inLibrary ? t.alreadyInLibrary : t.duplicateInSelection),
              ),
          ],
          const Divider(height: 32),
          Text(t.destination, style: Theme.of(context).textTheme.titleMedium),
          DropdownButtonFormField<String?>(
            initialValue: _destFolder,
            items: [
              DropdownMenuItem(value: null, child: Text(t.libraryRoot)),
              for (final f in folders) DropdownMenuItem(value: f.id, child: Text(f.name)),
            ],
            onChanged: (v) => setState(() => _destFolder = v),
          ),
          TextButton.icon(
            icon: const Icon(Icons.create_new_folder_outlined),
            label: Text(t.createFolder),
            onPressed: () async {
              final name = await _askName(context, t.createFolder);
              if (name == null || name.trim().isEmpty) return;
              final f = ref.read(documentRepositoryProvider).createFolder(name);
              setState(() => _destFolder = f.id);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.preserveHierarchy),
            subtitle: Text(t.preserveHierarchyBody(plan.folders.length)),
            value: _preserve,
            onChanged: (v) => setState(() => _preserve = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.groupImages),
            subtitle: Text(t.groupImagesBody),
            value: _group,
            onChanged: (v) => setState(() => _group = v),
          ),
          const Divider(height: 32),
          Row(children: [
            Expanded(child: Text(t.previewSelection(sel.length, plan.items.length), style: Theme.of(context).textTheme.titleMedium)),
            TextButton(
              onPressed: () => setState(() => _deselected.isEmpty
                  ? _deselected.addAll(plan.items.map((c) => c.relPath))
                  : _deselected.clear()),
              child: Text(_deselected.isEmpty ? t.selectNone : t.selectAll),
            ),
          ]),
          for (final c in plan.items.take(500))
            CheckboxListTile(
              dense: true,
              value: !_deselected.contains(c.relPath),
              onChanged: (v) => setState(() => v! ? _deselected.remove(c.relPath) : _deselected.add(c.relPath)),
              secondary: c.kind.isImage && c.kind != FileKind.heic
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Image.file(File(c.path), width: 40, height: 40, fit: BoxFit.cover, cacheWidth: 120,
                          errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined)),
                    )
                  : Icon(c.kind == FileKind.pdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined),
              title: Text(c.relPath, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('${c.kind.name.toUpperCase()} · ${t.pagesCount(c.pages)} · ${formatBytes(c.size)}'
                  '${c.encrypted ? ' · 🔒' : ''}'),
            ),
          if (plan.items.length > 500) Padding(padding: const EdgeInsets.all(8), child: Text(t.andMore(plan.items.length - 500))),
          if (plan.skipped.isNotEmpty) ...[
            const Divider(height: 32),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(t.skippedFiles(plan.skipped.length)),
              children: [
                for (final s in plan.skipped.take(200))
                  ListTile(dense: true, title: Text(s.relPath), subtitle: Text(_skipReason(t, s.reason))),
              ],
            ),
          ],
        ]),
      ),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            OutlinedButton(onPressed: () => setState(() => _stage = _Stage.select), child: Text(t.back)),
            const SizedBox(width: 12),
            Expanded(child: FilledButton(onPressed: sel.isEmpty ? null : _start, child: Text(t.startMigration))),
          ]),
        ),
      ),
    ]);
  }

  static String _skipReason(AppLocalizations t, SkipReason r) => switch (r) {
        SkipReason.unsupportedType => t.skipUnsupported,
        SkipReason.corrupt => t.skipCorrupt,
        SkipReason.backupArchive => t.skipBackupArchive,
        SkipReason.unsafeArchivePath => t.skipUnsafe,
        SkipReason.unreadable => t.skipUnreadable,
      };

  static Future<String?> _askName(BuildContext context, String title) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(MaterialLocalizations.of(ctx).okButtonLabel))],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(value, style: Theme.of(context).textTheme.titleLarge),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ]);
}

