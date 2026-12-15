import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/platform/files_bridge.dart';
import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../l10n/app_localizations.dart';
import '../backup/application/backup_settings.dart';
import '../cloud/application/cloud_connector.dart';
import '../documents/presentation/library_providers.dart';
import '../migration/application/migration_providers.dart';
import '../migration/presentation/migration_wizard_screen.dart' show formatBytes;
import '../sync/presentation/sync_center_screen.dart' show buildSyncEngine;

class _Usage {
  const _Usage(this.areas, this.free, this.temp);
  final Map<String, int> areas;
  final int? free;
  final int temp;
  int get total => areas.values.fold(0, (a, b) => a + b);
}

Future<int> _dirSize(Directory d) async {
  if (!d.existsSync()) return 0;
  var n = 0;
  await for (final e in d.list(recursive: true, followLinks: false)) {
    if (e is File) n += await e.length();
  }
  return n;
}

/// Storage Manager: what uses space, and safe ways to get it back. Nothing
/// here deletes an original without the user choosing it; duplicates and
/// large files go to the recycle bin, not straight to deletion.
class StorageManagerScreen extends ConsumerStatefulWidget {
  const StorageManagerScreen({super.key});
  @override
  ConsumerState<StorageManagerScreen> createState() => _StorageManagerScreenState();
}

class _StorageManagerScreenState extends ConsumerState<StorageManagerScreen> {
  late Future<_Usage> _usage = _measure();
  bool _busy = false;

  Future<_Usage> _measure() async {
    final st = ref.read(appStorageProvider);
    final root = st.root;
    final areas = <String, int>{
      'originals': await _dirSize(st.originals),
      'imports': await _dirSize(st.imports),
      'rendered': await _dirSize(st.rendered),
      'thumbs': await _dirSize(st.thumbs),
      'exports': await _dirSize(st.exports),
      'signatures': await _dirSize(st.signatures),
      'database': File(st.databasePath).existsSync() ? File(st.databasePath).lengthSync() : 0,
    };
    final tmp = await _dirSize(Directory(p.join(root.path, 'tmp')));
    var cache = 0;
    try {
      cache = await _dirSize(await getTemporaryDirectory());
    } catch (_) {}
    areas['temp'] = tmp + cache;
    int? free;
    try {
      free = await FilesBridge.instance.freeBytes(root.path);
    } catch (_) {}
    return _Usage(areas, free, tmp + cache);
  }

  void _refresh() {
    ref.read(libraryRevisionProvider.notifier).bump();
    setState(() => _usage = _measure());
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _clearTemp() async {
    final t = AppLocalizations.of(context);
    ref.read(migrationServiceProvider).cleanStagingIfIdle();
    var freed = 0;
    try {
      final cache = await getTemporaryDirectory();
      for (final e in cache.listSync()) {
        try {
          freed += e is File ? e.lengthSync() : await _dirSize(Directory(e.path));
          e.deleteSync(recursive: true);
        } catch (_) {}
      }
    } catch (_) {}
    final exports = ref.read(appStorageProvider).exports;
    for (final e in exports.listSync()) {
      try {
        freed += e is File ? e.lengthSync() : await _dirSize(Directory(e.path));
        e.deleteSync(recursive: true);
      } catch (_) {}
    }
    _refresh();
    if (mounted) _snack(t.freedSpace(formatBytes(freed)));
  }

  Future<bool> _confirm(String title, String body, String action) async {
    final t = AppLocalizations.of(context);
    return await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(title),
            content: Text(body),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.cancel)),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(action)),
            ],
          ),
        ) ==
        true;
  }

  Future<void> _emptyTrash(int count) async {
    final t = AppLocalizations.of(context);
    if (!await _confirm(t.emptyRecycleBin, t.emptyRecycleBinBody(count), t.delete)) return;
    final paths = ref.read(documentRepositoryProvider).purgeTrash(olderThan: Duration.zero);
    for (final f in paths) {
      try {
        File(f).deleteSync();
      } catch (_) {}
    }
    _refresh();
  }

  Future<void> _trashDuplicates(List<List<String>> groups) async {
    final t = AppLocalizations.of(context);
    final extra = groups.fold<int>(0, (a, g) => a + g.length - 1);
    if (!await _confirm(t.removeDuplicates, t.removeDuplicatesBody(extra), t.moveToRecycleBin)) return;
    // Keep the oldest copy of each group; never the only copy.
    final repo = ref.read(documentRepositoryProvider);
    final ldb = ref.read(libraryDatabaseProvider);
    final victims = <String>[];
    for (final g in groups) {
      final rows = ldb.db.select(
        'SELECT id FROM documents WHERE id IN (${List.filled(g.length, '?').join(',')}) ORDER BY created_at',
        g,
      );
      victims.addAll(rows.skip(1).map((r) => r['id'] as String));
    }
    repo.trash(victims);
    _refresh();
    if (mounted) _snack(t.movedToRecycleBin(victims.length));
  }

  Future<void> _freeUpWithCloud() async {
    final t = AppLocalizations.of(context);
    final s = ref.read(backupSettingsProvider);
    final acc = s.syncAccountId == null ? null : ref.read(cloudAccountsProvider).get(s.syncAccountId!);
    if (acc == null) {
      context.push(Routes.sync);
      return;
    }
    final ldb = ref.read(libraryDatabaseProvider);
    final rows = ldb.db.select('''
      SELECT d.id FROM documents d JOIN sync_records r ON r.document_id = d.id AND r.account_id = ?
      WHERE d.offline = 1 AND d.deleted_at IS NULL ORDER BY d.size_bytes DESC
    ''', [acc.id]);
    if (rows.isEmpty) {
      _snack(t.nothingSyncedYet);
      return;
    }
    if (!await _confirm(t.freeUpSpace, t.freeUpSpaceBody(rows.length), t.freeUpSpace)) return;
    setState(() => _busy = true);
    var freed = 0, kept = 0;
    try {
      final store = await ref.read(cloudConnectorProvider).storeFor(acc);
      final engine = buildSyncEngine(ref);
      for (final r in rows) {
        try {
          freed += await engine.makeCloudOnly(store, acc.id, r['id'] as String);
        } catch (_) {
          kept++; // unsynced changes or cloud copy not verified: stays local
        }
      }
    } catch (e) {
      if (mounted) _snack('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    _refresh();
    if (mounted) _snack('${t.freedSpace(formatBytes(freed))}${kept > 0 ? ' · ${t.keptLocal(kept)}' : ''}');
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    ref.watch(libraryRevisionProvider);
    final stats = ref.watch(storageStatsProvider);
    final repo = ref.read(documentRepositoryProvider);
    final ldb = ref.read(libraryDatabaseProvider);
    final dups = repo.duplicateGroups();
    final large = ldb.db.select(
        'SELECT id, title, size_bytes FROM documents WHERE deleted_at IS NULL AND size_bytes > 0 ORDER BY size_bytes DESC LIMIT 10');
    final cloudOnly = ldb.db.select('SELECT COUNT(*) AS n FROM documents WHERE offline = 0 AND deleted_at IS NULL').first['n'] as int;
    final lastBackup = ldb.db.select("SELECT finished_at FROM backup_runs WHERE status = 'succeeded' ORDER BY finished_at DESC LIMIT 1");
    final accounts = ref.watch(cloudAccountsProvider).list();
    final fmt = DateFormat.yMMMd(t.localeName).add_Hm();
    final names = {
      'originals': t.areaOriginals,
      'imports': t.areaImports,
      'rendered': t.areaRendered,
      'thumbs': t.areaThumbs,
      'exports': t.areaExports,
      'signatures': t.areaSignatures,
      'database': t.areaDatabase,
      'temp': t.areaTemp,
    };

    return Scaffold(
      appBar: AppBar(title: Text(t.storageManager)),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: ListView(children: [
          if (_busy) const LinearProgressIndicator(),
          FutureBuilder<_Usage>(
            future: _usage,
            builder: (c, snap) {
              final u = snap.data;
              return Card(
                margin: const EdgeInsets.all(16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.documentsCount(stats.documents), style: Theme.of(c).textTheme.titleMedium),
                    Text(t.pagesCount(stats.pages)),
                    const SizedBox(height: 8),
                    if (u == null)
                      const LinearProgressIndicator()
                    else ...[
                      Text(t.usedByLoloScan(formatBytes(u.total)), style: Theme.of(c).textTheme.titleSmall),
                      if (u.free != null) Text(t.freeSpace(formatBytes(u.free!))),
                      const SizedBox(height: 8),
                      for (final e in u.areas.entries.where((e) => e.value > 0))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(children: [
                            Expanded(flex: 3, child: Text(names[e.key] ?? e.key)),
                            Expanded(
                              flex: 4,
                              child: LinearProgressIndicator(value: u.total == 0 ? 0 : e.value / u.total, minHeight: 6),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(width: 72, child: Text(formatBytes(e.value), textAlign: TextAlign.end)),
                          ]),
                        ),
                    ],
                  ]),
                ),
              );
            },
          ),
          ListTile(title: Text(t.cleanUp, style: Theme.of(context).textTheme.titleSmall)),
          ListTile(
            leading: const Icon(Icons.cleaning_services_outlined),
            title: Text(t.clearTemporaryFiles),
            subtitle: Text(t.clearTemporaryFilesBody),
            onTap: _busy ? null : _clearTemp,
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(t.recycleBin),
            subtitle: Text(t.recycleBinCount(stats.inTrash)),
            trailing: stats.inTrash == 0
                ? null
                : TextButton(onPressed: () => _emptyTrash(stats.inTrash), child: Text(t.emptyRecycleBin)),
          ),
          ListTile(
            leading: const Icon(Icons.content_copy_outlined),
            title: Text(t.duplicates),
            subtitle: Text(t.duplicateGroupsCount(dups.length)),
            trailing: dups.isEmpty ? null : TextButton(onPressed: () => _trashDuplicates(dups), child: Text(t.review)),
          ),
          ListTile(
            leading: const Icon(Icons.compress),
            title: Text(t.optimizePdfs),
            subtitle: Text(t.optimizePdfsBody),
            onTap: () => context.go(Routes.tools),
          ),
          ListTile(
            leading: const Icon(Icons.cloud_upload_outlined),
            title: Text(t.freeUpSpace),
            subtitle: Text(t.freeUpSpaceHint(cloudOnly)),
            onTap: _busy ? null : _freeUpWithCloud,
          ),
          ListTile(title: Text(t.largestDocuments, style: Theme.of(context).textTheme.titleSmall)),
          for (final d in large)
            ListTile(
              dense: true,
              leading: const Icon(Icons.description_outlined),
              title: Text(d['title'] as String, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: Text(formatBytes(d['size_bytes'] as int)),
              onTap: () => context.push(Routes.document(d['id'] as String)),
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: Text(t.backupRestore),
            subtitle: Text(lastBackup.isEmpty || lastBackup.first['finished_at'] == null
                ? t.neverBackedUp
                : t.lastBackup(fmt.format(DateTime.fromMillisecondsSinceEpoch(lastBackup.first['finished_at'] as int)))),
            onTap: () => context.push(Routes.backup),
          ),
          ListTile(
            leading: const Icon(Icons.cloud_outlined),
            title: Text(t.connectedAccounts),
            subtitle: Text(t.accountsCount(accounts.length)),
            onTap: () => context.push(Routes.cloud),
          ),
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}
