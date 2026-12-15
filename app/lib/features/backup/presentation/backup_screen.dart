import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/backup/backup_archive.dart';
import '../../../core/backup/backup_crypto.dart';
import '../../../core/cloud/cloud_store.dart';
import '../../../core/providers.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/app_localizations.dart';
import '../../cloud/application/cloud_connector.dart';
import '../../cloud/data/cloud_accounts.dart';
import '../../cloud/presentation/cloud_center_screen.dart' show providerIcon;
import '../../migration/presentation/migration_wizard_screen.dart' show formatBytes;
import '../../settings/settings_controller.dart';
import '../application/background_jobs.dart';
import '../application/backup_settings.dart';
import '../application/cloud_backup.dart';
import '../data/library_snapshot.dart';

/// Backup & Restore: automatic cloud backup settings, Backup now, portable
/// `.loloscanbackup` export, restore from file or cloud, history.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});
  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  double? _progress;
  String? _status;

  SecretStore get _secrets => ref.read(secretStoreProvider);

  Map<String, Object?> _prefsExport() {
    final sp = ref.read(sharedPrefsProvider);
    // Appearance and behaviour only; nothing security-related (PIN, lock).
    const keys = ['themeMode', 'accent', 'locale', 'autoCapture', 'defaultFilter', 'gridView', 'wifiOnly'];
    return {for (final k in keys) if (sp.containsKey(k)) k: sp.get(k)};
  }

  Future<void> _applyPrefs(Map<String, Object?> prefs) async {
    final sp = ref.read(sharedPrefsProvider);
    for (final e in prefs.entries) {
      final v = e.value;
      if (v is bool) await sp.setBool(e.key, v);
      if (v is int) await sp.setInt(e.key, v);
      if (v is String) await sp.setString(e.key, v);
    }
    ref.invalidate(settingsProvider);
  }

  Future<String?> _askPassword({required bool confirm}) async {
    final t = AppLocalizations.of(context);
    final a = TextEditingController(), b = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.backupPassword),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: a, obscureText: true, decoration: InputDecoration(labelText: t.password)),
          if (confirm) TextField(controller: b, obscureText: true, decoration: InputDecoration(labelText: t.confirmPassword)),
          const SizedBox(height: 8),
          Text(confirm ? t.backupPasswordWarning : t.enterBackupPassword, style: Theme.of(c).textTheme.bodySmall),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(t.cancel)),
          FilledButton(
            onPressed: () {
              if (a.text.length < 8 || (confirm && a.text != b.text)) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.passwordRules)));
                return;
              }
              Navigator.pop(c, a.text);
            },
            child: Text(t.ok),
          ),
        ],
      ),
    );
  }

  Future<void> _busy(String status, Future<void> Function() f) async {
    setState(() {
      _status = status;
      _progress = null;
    });
    try {
      await f();
    } on BackupAuthError {
      if (mounted) _snack(AppLocalizations.of(context).wrongPassword);
    } on CloudAuthExpired {
      if (mounted) _snack(AppLocalizations.of(context).signInExpired);
    } catch (e) {
      _snack('$e');
    } finally {
      if (mounted) {
        setState(() {
          _status = null;
          _progress = null;
        });
      }
    }
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  CloudBackupService get _cloud => CloudBackupService(
        ldb: ref.read(libraryDatabaseProvider),
        root: ref.read(appStorageProvider).root,
        deviceId: ref.read(deviceIdProvider),
        appVersion: appVersion,
      );

  LibrarySnapshot get _snap =>
      LibrarySnapshot(ref.read(libraryDatabaseProvider), ref.read(appStorageProvider).root, appVersion: appVersion);

  Future<void> _backupNow(CloudAccount acc) async {
    final t = AppLocalizations.of(context);
    final s = ref.read(backupSettingsProvider);
    final password = s.encrypt ? await _secrets.read('backup.password') : null;
    if (s.encrypt && password == null) {
      _snack(t.setPasswordFirst);
      return;
    }
    await _busy(t.backingUp, () async {
      final store = await ref.read(cloudConnectorProvider).storeFor(acc);
      final r = await _cloud.run(store,
          accountId: acc.id,
          folder: acc.backupFolder,
          password: password,
          includeSignatures: s.includeSignatures,
          preferences: _prefsExport(),
          onProgress: (d, n, _) {
            if (mounted) setState(() => _progress = n == 0 ? null : d / n);
          });
      await _cloud.prune(store, acc.id, acc.backupFolder, keep: s.keepSnapshots, password: password);
      ref.read(cloudAccountsProvider).touch(acc.id);
      _snack(t.backupDone(r.uploadedFiles, formatBytes(r.uploadedBytes)));
    });
  }

  Future<void> _exportFile() async {
    final t = AppLocalizations.of(context);
    final encrypt = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.exportBackupFile),
        content: Text(t.exportBackupBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.withoutPassword)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t.withPassword)),
        ],
      ),
    );
    if (encrypt == null) return;
    final password = encrypt ? await _askPassword(confirm: true) : null;
    if (encrypt && password == null) return;
    final s = ref.read(backupSettingsProvider);
    await _busy(t.backingUp, () async {
      final stamp = DateFormat('yyyyMMdd-HHmm').format(DateTime.now());
      final dest = File(p.join(ref.read(appStorageProvider).exports.path, 'LoloScan-$stamp.loloscanbackup'));
      await _snap.backup(dest, BackupOptions(password: password, includeSignatures: s.includeSignatures && encrypt, preferences: _prefsExport()),
          onProgress: (d, n) {
        if (mounted) setState(() => _progress = n == 0 ? null : d / n);
      });
      setState(() => _status = t.verifying);
      final damaged = await _snap.verify(dest, password: password);
      if (damaged.isNotEmpty) throw StateError('verification failed: ${damaged.length} files');
      await SharePlus.instance.share(ShareParams(files: [XFile(dest.path)], text: t.backupFileShareText));
    });
  }

  Future<void> _restoreFile() async {
    final t = AppLocalizations.of(context);
    final f = await FilePicker.pickFile(type: FileType.any);
    final path = f?.path;
    if (path == null) return;
    BackupHeader header;
    try {
      (header, _, _) = await BackupArchive.readHeader(File(path));
    } on BackupFormatError catch (e) {
      _snack('${t.notABackup}\n${e.message}');
      return;
    }
    final password = header.encrypted ? await _askPassword(confirm: false) : null;
    if (header.encrypted && password == null) return;
    List<BackupDocumentEntry> docs = const [];
    await _busy(t.verifying, () async => docs = await _snap.listDocuments(File(path), password: password));
    if (docs.isEmpty || !mounted) return;
    final sel = await _chooseDocuments(docs.map((d) => (d.id, d.title, d.pages)).toList(),
        '${DateFormat.yMMMd(t.localeName).add_Hm().format(header.created.toLocal())} · ${header.appVersion}');
    if (sel == null) return;
    await _busy(t.restoring, () async {
      final r = await _snap.restore(File(path), RestoreOptions(documentIds: sel.$1, policy: sel.$2, confirmedReplace: sel.$3),
          password: password, onProgress: (d, n) {
        if (mounted) setState(() => _progress = n == 0 ? null : d / n);
      });
      if (sel.$4) await _applyPrefs(r.preferences);
      ref.read(libraryRevisionProvider.notifier).bump();
      _showReport(r);
    });
  }

  Future<void> _restoreCloud(CloudAccount acc) async {
    final t = AppLocalizations.of(context);
    List<RemoteSnapshot> snaps = const [];
    CloudStore? store;
    await _busy(t.loading, () async {
      store = await ref.read(cloudConnectorProvider).storeFor(acc);
      snaps = await _cloud.snapshots(store!, acc.backupFolder);
    });
    if (!mounted || store == null) return;
    if (snaps.isEmpty) {
      _snack(t.noBackupsFound);
      return;
    }
    final snap = await showModalBottomSheet<RemoteSnapshot>(
      context: context,
      showDragHandle: true,
      builder: (c) => ListView(children: [
        Padding(padding: const EdgeInsets.all(16), child: Text(t.chooseRestorePoint, style: Theme.of(c).textTheme.titleMedium)),
        for (final s in snaps)
          ListTile(
            leading: Icon(s.encrypted ? Icons.lock_outline : Icons.history),
            title: Text(s.time == null ? s.name : DateFormat.yMMMd(t.localeName).add_Hm().format(s.time!.toLocal())),
            subtitle: Text(s.device == ref.read(deviceIdProvider) ? t.thisDevice : s.device),
            onTap: () => Navigator.pop(c, s),
          ),
      ]),
    );
    if (snap == null) return;
    final password = snap.encrypted ? await _askPassword(confirm: false) : null;
    if (snap.encrypted && password == null) return;
    final sel = await _chooseDocuments(null, snap.name);
    if (sel == null) return;
    await _busy(t.restoring, () async {
      final missing = await _cloud.verify(store!, acc.backupFolder, snap, password: password);
      if (missing.isNotEmpty) _snack(t.backupIncomplete(missing.length));
      final r = await _cloud.restore(store!, acc.backupFolder, snap,
          RestoreOptions(policy: sel.$2, confirmedReplace: sel.$3), password: password, onProgress: (d, n) {
        if (mounted) setState(() => _progress = n == 0 ? null : d / n);
      });
      if (sel.$4) await _applyPrefs(r.preferences);
      ref.read(libraryRevisionProvider.notifier).bump();
      _showReport(r);
    });
  }

  /// Returns (selected ids or null for all, policy, replace confirmed, restore prefs).
  Future<(Set<String>?, ConflictPolicy, bool, bool)?> _chooseDocuments(List<(String, String, int)>? docs, String subtitle) {
    final t = AppLocalizations.of(context);
    final selected = <String>{...?docs?.map((d) => d.$1)};
    var policy = ConflictPolicy.keepBoth;
    var prefs = false;
    return showDialog<(Set<String>?, ConflictPolicy, bool, bool)>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(t.restore),
          content: SizedBox(
            width: 480,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(subtitle, style: Theme.of(c).textTheme.bodySmall),
              const SizedBox(height: 8),
              Text(t.ifDocumentExists),
              RadioGroup<ConflictPolicy>(
                groupValue: policy,
                onChanged: (v) => set(() => policy = v!),
                child: Column(children: [
                  RadioListTile(dense: true, value: ConflictPolicy.keepBoth, title: Text(t.keepBoth)),
                  RadioListTile(dense: true, value: ConflictPolicy.skip, title: Text(t.skipExisting)),
                  RadioListTile(dense: true, value: ConflictPolicy.replace, title: Text(t.replaceExisting), subtitle: Text(t.replaceExistingBody)),
                ]),
              ),
              CheckboxListTile(dense: true, value: prefs, onChanged: (v) => set(() => prefs = v!), title: Text(t.restorePreferences)),
              if (docs != null) ...[
                const Divider(),
                Text(t.documentsSelected(selected.length, docs.length)),
                Flexible(
                  child: ListView(shrinkWrap: true, children: [
                    for (final d in docs)
                      CheckboxListTile(
                        dense: true,
                        value: selected.contains(d.$1),
                        onChanged: (v) => set(() => v! ? selected.add(d.$1) : selected.remove(d.$1)),
                        title: Text(d.$2),
                        subtitle: Text(t.pagesCount(d.$3)),
                      ),
                  ]),
                ),
              ],
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(t.cancel)),
            FilledButton(
              onPressed: () async {
                var confirmed = false;
                if (policy == ConflictPolicy.replace) {
                  confirmed = await showDialog<bool>(
                        context: c,
                        builder: (d) => AlertDialog(
                          content: Text(t.replaceConfirm),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t.cancel)),
                            FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(t.replaceExisting)),
                          ],
                        ),
                      ) ??
                      false;
                  if (!confirmed) return;
                }
                if (c.mounted) {
                  Navigator.pop(c, (docs == null || selected.length == docs.length ? null : selected, policy, confirmed, prefs));
                }
              },
              child: Text(t.restore),
            ),
          ],
        ),
      ),
    );
  }

  void _showReport(RestoreReport r) {
    final t = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        icon: Icon(r.damaged.isEmpty ? Icons.check_circle_outline : Icons.warning_amber),
        title: Text(t.restoreFinished),
        content: Text(t.restoreSummary(r.restored, r.duplicates, r.keptBoth, r.replaced, r.skipped, r.damaged.length)),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(t.ok))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final s = ref.watch(backupSettingsProvider);
    final ctl = ref.read(backupSettingsProvider.notifier);
    final accounts = ref.read(cloudAccountsProvider).list();
    final acc = s.accountId == null ? null : accounts.where((a) => a.id == s.accountId).firstOrNull;
    final runs = ref.read(libraryDatabaseProvider).db.select('SELECT * FROM backup_runs ORDER BY started_at DESC LIMIT 30');
    final lastOk = runs.where((r) => r['status'] == 'succeeded').firstOrNull;
    final lastOkTime = lastOk == null ? null : DateTime.fromMillisecondsSinceEpoch(lastOk['finished_at'] as int);
    final next = lastOkTime != null && s.schedule.period != null ? lastOkTime.add(s.schedule.period!) : null;
    final fmt = DateFormat.yMMMd(t.localeName).add_Hm();

    Future<void> changed() => BackgroundJobs.reschedule(ref.read(backupSettingsProvider));

    return Scaffold(
      appBar: AppBar(title: Text(t.backupRestore)),
      body: AbsorbPointer(
        absorbing: _status != null,
        child: ListView(children: [
          if (_status != null) ...[
            LinearProgressIndicator(value: _progress),
            Padding(padding: const EdgeInsets.all(12), child: Text(_status!)),
          ],
          Card(
            margin: const EdgeInsets.all(16),
            child: Column(children: [
              ListTile(
                leading: Icon(lastOk == null ? Icons.cloud_off : Icons.cloud_done_outlined),
                title: Text(lastOkTime == null ? t.neverBackedUp : t.lastBackup(fmt.format(lastOkTime))),
                subtitle: Text(next == null ? t.scheduleLabel(_scheduleName(t, s.schedule)) : t.nextBackup(fmt.format(next))),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.backup_outlined),
                      label: Text(t.backupNow),
                      onPressed: acc == null || !s.consented ? null : () => _backupNow(acc),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
          _Header(t.destination),
          if (accounts.isEmpty)
            ListTile(leading: const Icon(Icons.add_link), title: Text(t.connectCloudFirst), onTap: () => context.push(Routes.cloud))
          else
            RadioGroup<String>(
              groupValue: s.accountId,
              onChanged: (v) async {
                await ctl.setAccount(v);
                await changed();
              },
              child: Column(children: [
                for (final a in accounts)
                  RadioListTile<String>(
                    value: a.id,
                    secondary: Icon(providerIcon(a.provider)),
                    title: Text(a.label),
                    subtitle: Text('${a.provider.label} · ${a.backupFolder}'),
                  ),
              ]),
            ),
          SwitchListTile(
            title: Text(t.cloudConsentTitle),
            subtitle: Text(t.cloudConsentShort),
            value: s.consented,
            onChanged: (v) async {
              await ctl.setBool('backup.consent', v);
              await changed();
            },
          ),
          _Header(t.schedule),
          RadioGroup<BackupSchedule>(
            groupValue: s.schedule,
            onChanged: (v) async {
              await ctl.setSchedule(v!);
              await changed();
            },
            child: Column(children: [
              for (final sc in BackupSchedule.values) RadioListTile<BackupSchedule>(value: sc, title: Text(_scheduleName(t, sc))),
            ]),
          ),
          SwitchListTile(
            title: Text(t.wifiOnly),
            value: s.wifiOnly,
            onChanged: (v) async {
              await ctl.setBool('wifiOnly', v);
              ref.invalidate(settingsProvider);
              await changed();
            },
          ),
          SwitchListTile(
            title: Text(t.allowMobileData),
            subtitle: Text(t.allowMobileDataBody),
            value: s.allowMobileData,
            onChanged: s.wifiOnly
                ? null
                : (v) async {
                    await ctl.setBool('backup.mobileData', v);
                    await changed();
                  },
          ),
          SwitchListTile(
            title: Text(t.whileCharging),
            value: s.chargingOnly,
            onChanged: (v) async {
              await ctl.setBool('backup.charging', v);
              await changed();
            },
          ),
          ListTile(dense: true, leading: const Icon(Icons.battery_saver_outlined), title: Text(t.batteryNote)),
          _Header(t.encryption),
          SwitchListTile(
            title: Text(t.encryptBackups),
            subtitle: Text(t.encryptBackupsBody),
            value: s.encrypt,
            onChanged: (v) async {
              if (v) {
                final pw = await _askPassword(confirm: true);
                if (pw == null) return;
                await _secrets.write('backup.password', pw);
              }
              await ctl.setBool('backup.encrypt', v);
            },
          ),
          SwitchListTile(
            title: Text(t.includeSignatures),
            subtitle: Text(t.includeSignaturesBody),
            value: s.includeSignatures && s.encrypt,
            onChanged: s.encrypt ? (v) => ctl.setBool('backup.signatures', v) : null,
          ),
          _Header(t.restore),
          for (final a in accounts)
            ListTile(
              leading: const Icon(Icons.cloud_download_outlined),
              title: Text(t.restoreFrom(a.label)),
              onTap: () => _restoreCloud(a),
            ),
          ListTile(leading: const Icon(Icons.file_open_outlined), title: Text(t.restoreFromFile), subtitle: Text(t.restoreFromFileBody), onTap: _restoreFile),
          _Header(t.portableBackup),
          ListTile(leading: const Icon(Icons.archive_outlined), title: Text(t.exportBackupFile), subtitle: Text(t.exportBackupFileBody), onTap: _exportFile),
          _Header(t.backupHistory),
          if (runs.isEmpty) ListTile(title: Text(t.noBackupsYet)),
          for (final r in runs)
            ListTile(
              dense: true,
              leading: Icon(switch (r['status']) {
                'succeeded' => Icons.check_circle_outline,
                'running' => Icons.sync,
                'cancelled' => Icons.cancel_outlined,
                _ => Icons.error_outline,
              }),
              title: Text(fmt.format(DateTime.fromMillisecondsSinceEpoch(r['started_at'] as int))),
              subtitle: Text(r['status'] == 'failed'
                  ? '${r['error']}'
                  : '${t.documentsCount(r['documents'] as int)} · ${formatBytes(r['bytes'] as int)} · ${r['trigger']}'
                      '${r['encrypted'] == 1 ? ' · 🔒' : ''}${r['verified'] == 1 ? ' · ✓' : ''}'),
            ),
          const SizedBox(height: 32),
        ]),
      ),
    );
  }

  static String _scheduleName(AppLocalizations t, BackupSchedule s) => switch (s) {
        BackupSchedule.manual => t.scheduleManual,
        BackupSchedule.afterScan => t.scheduleAfterScan,
        BackupSchedule.hourly => t.scheduleHourly,
        BackupSchedule.daily => t.scheduleDaily,
        BackupSchedule.weekly => t.scheduleWeekly,
      };
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 24, 16, 4),
        child: Text(text, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}

