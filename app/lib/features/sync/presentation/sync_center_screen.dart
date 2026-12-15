import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/cloud/cloud_store.dart';
import '../../../core/providers.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/app_localizations.dart';
import '../../backup/application/background_jobs.dart';
import '../../backup/application/backup_settings.dart';
import '../../cloud/application/cloud_connector.dart';
import '../../cloud/data/cloud_accounts.dart';
import '../../cloud/presentation/cloud_center_screen.dart' show providerIcon;
import '../../documents/presentation/library_providers.dart';
import '../application/sync_engine.dart';

SyncEngine buildSyncEngine(WidgetRef ref) => SyncEngine(
      ldb: ref.read(libraryDatabaseProvider),
      root: ref.read(appStorageProvider).root,
      deviceId: ref.read(deviceIdProvider),
      onDocumentChanged: (_) async => ref.read(libraryRevisionProvider.notifier).bump(),
    );

/// Sync Center: keeps this device's library equal to the user's chosen cloud
/// account. Offline-first; conflicts become copies; deletions do not travel
/// unless the user turns that on.
class SyncCenterScreen extends ConsumerStatefulWidget {
  const SyncCenterScreen({super.key});
  @override
  ConsumerState<SyncCenterScreen> createState() => _SyncCenterScreenState();
}

class _SyncCenterScreenState extends ConsumerState<SyncCenterScreen> {
  bool _running = false;

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _syncNow(CloudAccount acc, {bool allowMass = false}) async {
    final t = AppLocalizations.of(context);
    final s = ref.read(backupSettingsProvider);
    setState(() => _running = true);
    try {
      final store = await ref.read(cloudConnectorProvider).storeFor(acc);
      final r = await buildSyncEngine(ref).sync(
        store,
        accountId: acc.id,
        o: SyncOptions(folderIds: s.syncFolders, propagateDeletions: s.syncDeletions, allowMassDeletion: allowMass),
      );
      ref.read(libraryRevisionProvider.notifier).bump();
      if (mounted) _snack(t.syncSummary(r.uploaded, r.downloaded, r.conflicts));
    } on MassDeletionBlocked catch (e) {
      if (!mounted) return;
      setState(() => _running = false);
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.warning_amber_rounded),
          title: Text(t.massDeletionTitle),
          content: Text(t.massDeletionBody(e.count, e.total)),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(c, false), child: Text(t.cancel)),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t.massDeletionConfirm)),
          ],
        ),
      );
      if (ok == true) return _syncNow(acc, allowMass: true);
    } on CloudAuthExpired {
      if (mounted) _snack(t.signInExpired);
    } catch (e) {
      if (mounted) _snack(t.syncFailed('$e'));
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _pickFolders(Set<String>? current) async {
    final t = AppLocalizations.of(context);
    final folders = ref.read(folderListProvider(null));
    var all = current == null;
    final chosen = {...?current};
    final res = await showDialog<Set<String>?>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(t.syncFolders),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(shrinkWrap: true, children: [
              CheckboxListTile(value: all, title: Text(t.wholeLibrary), onChanged: (v) => set(() => all = v ?? true)),
              const Divider(),
              for (final f in folders)
                CheckboxListTile(
                  value: all || chosen.contains(f.id),
                  title: Text(f.name),
                  onChanged: all ? null : (v) => set(() => v == true ? chosen.add(f.id) : chosen.remove(f.id)),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(t.cancel)),
            FilledButton(onPressed: () => Navigator.pop(c, all ? <String>{'*'} : chosen), child: Text(t.save)),
          ],
        ),
      ),
    );
    if (res == null) return;
    await ref.read(backupSettingsProvider.notifier).setSyncFolders(res.contains('*') ? null : res);
  }

  Future<void> _download(CloudAccount acc, String docId) async {
    final t = AppLocalizations.of(context);
    setState(() => _running = true);
    try {
      final store = await ref.read(cloudConnectorProvider).storeFor(acc);
      await buildSyncEngine(ref).makeAvailableOffline(store, docId);
      if (mounted) _snack(t.downloadedForOffline);
    } catch (e) {
      if (mounted) _snack('$e');
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final s = ref.watch(backupSettingsProvider);
    final ctl = ref.read(backupSettingsProvider.notifier);
    ref.watch(libraryRevisionProvider);
    final accounts = ref.watch(cloudAccountsProvider).list();
    final acc = accounts.where((a) => a.id == s.syncAccountId).firstOrNull;
    final ldb = ref.read(libraryDatabaseProvider);
    final engine = buildSyncEngine(ref);
    final pending = acc == null ? 0 : engine.pendingUploads(acc.id);
    final runs = ldb.db.select('SELECT * FROM sync_runs ORDER BY started_at DESC LIMIT 20');
    final cloudOnly = ldb.db.select('SELECT id, title FROM documents WHERE offline = 0 AND deleted_at IS NULL ORDER BY title');
    final folders = ref.watch(folderListProvider(null));
    final fmt = DateFormat.yMMMd(t.localeName).add_Hm();
    Future<void> changed() => BackgroundJobs.reschedule(ref.read(backupSettingsProvider));

    String folderLabel() {
      if (s.syncFolders == null) return t.wholeLibrary;
      final names = folders.where((f) => s.syncFolders!.contains(f.id)).map((f) => f.name).toList();
      return names.isEmpty ? t.noFoldersSelected : names.join('، ');
    }

    return Scaffold(
      appBar: AppBar(title: Text(t.syncCenter)),
      body: ListView(children: [
        if (_running) const LinearProgressIndicator(),
        Card(
          margin: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(s.syncEnabled && acc != null ? Icons.sync : Icons.sync_disabled, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    acc == null
                        ? t.syncChooseAccount
                        : s.syncEnabled
                            ? t.syncOnWith(acc.label)
                            : t.syncOff,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              if (acc != null) Text(t.pendingChanges(pending)),
              if (runs.isNotEmpty)
                Text(t.lastSync(fmt.format(DateTime.fromMillisecondsSinceEpoch(runs.first['started_at'] as int)))),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.sync),
                label: Text(t.syncNow),
                onPressed: acc == null || !s.consented || _running ? null : () => _syncNow(acc),
              ),
            ]),
          ),
        ),
        ListTile(title: Text(t.syncAccount, style: Theme.of(context).textTheme.titleSmall)),
        if (accounts.isEmpty)
          ListTile(
            leading: const Icon(Icons.add_link),
            title: Text(t.connectCloudFirst),
            onTap: () => context.push(Routes.cloud),
          ),
        RadioGroup<String>(
          groupValue: s.syncAccountId,
          onChanged: (v) async {
            await ctl.setSyncAccount(v);
            await changed();
          },
          child: Column(children: [
            for (final a in accounts)
              RadioListTile<String>(value: a.id, secondary: Icon(providerIcon(a.provider)), title: Text(a.label)),
          ]),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.verified_user_outlined),
          title: Text(t.cloudConsentTitle),
          subtitle: Text(t.cloudConsentShort),
          value: s.consented,
          onChanged: (v) async {
            await ctl.setBool('backup.consent', v);
            await changed();
          },
        ),
        SwitchListTile(
          secondary: const Icon(Icons.autorenew),
          title: Text(t.autoSync),
          subtitle: Text(t.autoSyncBody),
          value: s.syncEnabled,
          onChanged: acc == null || !s.consented
              ? null
              : (v) async {
                  await ctl.setBool('sync.enabled', v);
                  await changed();
                },
        ),
        ListTile(
          leading: const Icon(Icons.folder_copy_outlined),
          title: Text(t.syncFolders),
          subtitle: Text(folderLabel()),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _pickFolders(s.syncFolders),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.delete_sweep_outlined),
          title: Text(t.syncDeletions),
          subtitle: Text(t.syncDeletionsBody),
          value: s.syncDeletions,
          onChanged: (v) => ctl.setBool('sync.deletions', v),
        ),
        const Divider(),
        ListTile(title: Text(t.cloudOnlyDocuments, style: Theme.of(context).textTheme.titleSmall)),
        if (cloudOnly.isEmpty) ListTile(dense: true, title: Text(t.noCloudOnlyDocuments)),
        for (final d in cloudOnly)
          ListTile(
            leading: const Icon(Icons.cloud_outlined),
            title: Text(d['title'] as String),
            trailing: IconButton(
              tooltip: t.downloadForOffline,
              icon: const Icon(Icons.download_for_offline_outlined),
              onPressed: acc == null || _running ? null : () => _download(acc, d['id'] as String),
            ),
          ),
        const Divider(),
        ListTile(title: Text(t.syncHistory, style: Theme.of(context).textTheme.titleSmall)),
        if (runs.isEmpty) ListTile(dense: true, title: Text(t.noSyncYet)),
        for (final r in runs)
          ListTile(
            dense: true,
            leading: Icon(switch (r['status']) {
              'succeeded' => Icons.check_circle_outline,
              'failed' => Icons.error_outline,
              _ => Icons.hourglass_empty,
            }),
            title: Text(fmt.format(DateTime.fromMillisecondsSinceEpoch(r['started_at'] as int))),
            subtitle: Text(r['status'] == 'failed'
                ? '${r['error'] ?? ''}'
                : t.syncSummary(r['uploaded'] as int? ?? 0, r['downloaded'] as int? ?? 0, r['conflicts'] as int? ?? 0)),
          ),
        const SizedBox(height: 24),
      ]),
    );
  }
}
