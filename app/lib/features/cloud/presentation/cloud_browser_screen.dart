import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/cloud/cloud_store.dart';
import '../../../core/migration/import_plan.dart';
import '../../../core/pdf/page_layout.dart';
import '../../../core/providers.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/app_localizations.dart';
import '../../migration/presentation/migration_wizard_screen.dart' show formatBytes;
import '../../scanner/application/scan_service.dart';
import '../application/cloud_connector.dart';
import '../data/cloud_accounts.dart';

/// Browses the LoloScan folder of a connected account: open folders, create
/// folders, import files into the library (downloads from CamScanner Cloud
/// exports, Drive, OneDrive, Dropbox…), download, share links, upload.
class CloudBrowserScreen extends ConsumerStatefulWidget {
  const CloudBrowserScreen({super.key, required this.accountId, this.path = ''});
  final String accountId;
  final String path;
  @override
  ConsumerState<CloudBrowserScreen> createState() => _CloudBrowserScreenState();
}

class _CloudBrowserScreenState extends ConsumerState<CloudBrowserScreen> {
  late String _path = widget.path;
  Future<List<CloudEntry>>? _list;
  CloudStore? _store;
  late final CloudAccount _account = ref.read(cloudAccountsProvider).get(widget.accountId)!;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => setState(() {
        _list = ref.read(cloudConnectorProvider).storeFor(_account).then((s) async {
          _store = s;
          final l = await s.list(_path);
          l.sort((a, b) => a.isFolder == b.isFolder ? a.name.toLowerCase().compareTo(b.name.toLowerCase()) : (a.isFolder ? -1 : 1));
          return l;
        });
      });

  Directory _staging() => Directory(p.join(ref.read(appStorageProvider).root.path, 'tmp',
      'import_cloud_${DateTime.now().millisecondsSinceEpoch}'))
    ..createSync(recursive: true);

  Future<void> _run(Future<void> Function() f) async {
    final t = AppLocalizations.of(context);
    try {
      await runWithProgressDialog(context, t.working, f);
    } on CloudAuthExpired {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.signInExpired)));
    }
  }

  Future<void> _import(List<CloudEntry> files) async {
    final entries = <ImportSourceEntry>[];
    await _run(() async {
      final dir = _staging();
      for (final f in files.where((e) => !e.isFolder)) {
        final dest = File(p.join(dir.path, f.name));
        await _store!.download(f.path, dest);
        entries.add(ImportSourceEntry(path: dest.path, relPath: f.name, modified: f.modified));
      }
    });
    if (!mounted || entries.isEmpty) return;
    context.push(Routes.migrationWizard(source: 'other', mode: 'cloud'), extra: entries);
  }

  Future<void> _download(CloudEntry f) async {
    final dest = File(p.join(ref.read(appStorageProvider).exports.path, f.name));
    await _run(() => _store!.download(f.path, dest));
    if (dest.existsSync()) await SharePlus.instance.share(ShareParams(files: [XFile(dest.path)]));
  }

  Future<void> _shareLink(CloudEntry f) async {
    final t = AppLocalizations.of(context);
    String? link;
    await _run(() async => link = await _store!.shareLink(f.path));
    if (!mounted) return;
    if (link == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.shareLinkUnsupported)));
      return;
    }
    await Clipboard.setData(ClipboardData(text: link!));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.linkCopied)));
  }

  Future<void> _upload() async {
    final t = AppLocalizations.of(context);
    final docs = ref.read(documentRepositoryProvider).list(limit: 500);
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => ListView(children: [
        Padding(padding: const EdgeInsets.all(16), child: Text(t.uploadDocument, style: Theme.of(c).textTheme.titleMedium)),
        for (final d in docs) ListTile(title: Text(d.title), subtitle: Text(t.pagesCount(d.pageCount)), onTap: () => Navigator.pop(c, d.id)),
      ]),
    );
    if (picked == null || !mounted) return;
    await _run(() async {
      final pdf = await ref.read(scanServiceProvider).exportPdf(picked, const ExportOptions());
      await _store!.ensureFolders(_path);
      await _store!.upload(joinPath(_path, p.basename(pdf)), File(pdf));
    });
    _reload();
  }

  Future<void> _mkdir() async {
    final t = AppLocalizations.of(context);
    final c = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(t.createFolder),
        content: TextField(controller: c, autofocus: true),
        actions: [FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: Text(t.ok))],
      ),
    );
    if (name == null || name.isEmpty) return;
    await _run(() async {
      await _store!.ensureFolders(_path);
      await _store!.createFolder(joinPath(_path, name));
    });
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return PopScope(
      canPop: _path.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _path = parentOf(_path);
          _reload();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_path.isEmpty ? _account.label : _path.split('/').last),
          actions: [
            IconButton(tooltip: t.createFolder, icon: const Icon(Icons.create_new_folder_outlined), onPressed: _mkdir),
            IconButton(tooltip: t.refresh, icon: const Icon(Icons.refresh), onPressed: _reload),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: _upload, icon: const Icon(Icons.upload), label: Text(t.uploadDocument)),
        body: FutureBuilder<List<CloudEntry>>(
          future: _list,
          builder: (_, s) {
            if (s.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(s.error is CloudAuthExpired ? t.signInExpired : '${s.error}', textAlign: TextAlign.center),
                ),
              );
            }
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            final items = s.data!;
            final files = items.where((e) => !e.isFolder).toList();
            return ListView(padding: const EdgeInsets.only(bottom: 96), children: [
              ListTile(dense: true, leading: const Icon(Icons.folder_special_outlined), title: Text('LoloScan/${_path.isEmpty ? '' : _path}')),
              if (files.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.download_for_offline_outlined),
                  title: Text(t.importAllHere(files.length)),
                  onTap: () => _import(files),
                ),
              if (items.isEmpty) Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(t.emptyFolder))),
              for (final e in items)
                ListTile(
                  leading: Icon(e.isFolder ? Icons.folder : Icons.insert_drive_file_outlined),
                  title: Text(e.name),
                  subtitle: e.isFolder ? null : Text(e.size == null ? '' : formatBytes(e.size!)),
                  onTap: e.isFolder
                      ? () {
                          _path = e.path;
                          _reload();
                        }
                      : null,
                  trailing: e.isFolder
                      ? const Icon(Icons.chevron_right)
                      : PopupMenuButton<String>(
                          onSelected: (v) => switch (v) {
                            'import' => _import([e]),
                            'download' => _download(e),
                            _ => _shareLink(e),
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(value: 'import', child: Text(t.importToLibrary)),
                            PopupMenuItem(value: 'download', child: Text(t.downloadAndShare)),
                            PopupMenuItem(value: 'link', child: Text(t.copyShareLink)),
                          ],
                        ),
                ),
            ]);
          },
        ),
      ),
    );
  }
}

/// Like runWithProgress but rethrows so callers can react to specific errors.
Future<void> runWithProgressDialog(BuildContext context, String label, Future<void> Function() task) async {
  final nav = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(content: Row(children: [const CircularProgressIndicator(), const SizedBox(width: 20), Expanded(child: Text(label))])),
    ),
  );
  try {
    await task();
  } catch (e) {
    if (e is! CloudAuthExpired && context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text('$e')));
    }
    if (e is CloudAuthExpired) rethrow;
  } finally {
    nav.pop();
  }
}
