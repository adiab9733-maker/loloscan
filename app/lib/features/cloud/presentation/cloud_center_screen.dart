import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/cloud/cloud_store.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/app_localizations.dart';
import '../../backup/application/backup_settings.dart';
import '../../migration/presentation/migration_wizard_screen.dart' show formatBytes;
import '../application/cloud_connector.dart';
import '../data/cloud_accounts.dart';

IconData providerIcon(CloudProvider p) => switch (p) {
      CloudProvider.googleDrive => Icons.add_to_drive,
      CloudProvider.oneDrive => Icons.cloud_queue,
      CloudProvider.dropbox => Icons.inbox_outlined,
      CloudProvider.box => Icons.inventory_2_outlined,
      CloudProvider.supabase => Icons.cloud_done_outlined,
      CloudProvider.nextcloud => Icons.dns_outlined,
      CloudProvider.webdav => Icons.lan_outlined,
      CloudProvider.s3 => Icons.storage,
    };

/// Cloud Storage Center: connected accounts, quotas, add/reconnect/remove,
/// browse. The user's own accounts are used; no LoloScan subscription needed.
class CloudCenterScreen extends ConsumerStatefulWidget {
  const CloudCenterScreen({super.key});
  @override
  ConsumerState<CloudCenterScreen> createState() => _CloudCenterScreenState();
}

class _CloudCenterScreenState extends ConsumerState<CloudCenterScreen> {
  final _quota = <String, Future<CloudQuota?>>{};

  CloudAccountsRepository get _repo => ref.read(cloudAccountsProvider);
  CloudConnector get _conn => ref.read(cloudConnectorProvider);

  Future<CloudQuota?> _q(CloudAccount a) =>
      _quota.putIfAbsent(a.id, () => _conn.storeFor(a).then((s) => s.quota()));

  Future<void> _guard(Future<void> Function() f) async {
    final t = AppLocalizations.of(context);
    try {
      await f();
    } on CloudAuthExpired catch (e) {
      if (mounted) _snack('${t.signInExpired} ${e.detail ?? ''}');
    } catch (e) {
      if (mounted) _snack('$e');
    }
    if (mounted) setState(_quota.clear);
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<bool> _consent() async {
    if (ref.read(backupSettingsProvider).consented) return true;
    final t = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.cloud_upload_outlined),
        title: Text(t.cloudConsentTitle),
        content: Text(t.cloudConsentBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t.agree)),
        ],
      ),
    );
    if (ok == true) await ref.read(backupSettingsProvider.notifier).setBool('backup.consent', true);
    return ok == true;
  }

  Future<void> _add() async {
    final t = AppLocalizations.of(context);
    final p = await showModalBottomSheet<CloudProvider>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          for (final p in CloudProvider.values)
            Builder(builder: (_) {
              final reason = providerUnavailableReason(p);
              return ListTile(
                leading: Icon(providerIcon(p)),
                title: Text(p == CloudProvider.supabase ? t.loloScanCloud : p.label),
                subtitle: Text(reason == null
                    ? (p == CloudProvider.googleDrive ? t.recommended : t.useYourAccount)
                    : t.notConfiguredInBuild(reason)),
                enabled: reason == null,
                onTap: () => Navigator.pop(ctx, p),
              );
            }),
          ListTile(
            leading: const Icon(Icons.apple),
            title: const Text('iCloud Drive'),
            subtitle: Text(t.iCloudNote),
            enabled: false,
          ),
        ]),
      ),
    );
    if (p == null || !mounted || !await _consent() || !mounted) return;
    await _guard(() async {
      switch (p) {
        case CloudProvider.googleDrive:
          await _conn.connectGoogleDrive();
        case CloudProvider.oneDrive || CloudProvider.dropbox || CloudProvider.box:
          await _conn.connectOAuth(p);
        case CloudProvider.supabase:
          await _conn.connectLoloScanCloud();
        case CloudProvider.webdav || CloudProvider.nextcloud:
          final r = await showDialog<Map<String, String>>(context: context, builder: (_) => _WebDavDialog(provider: p));
          if (r != null) {
            await _conn.connectWebDav(provider: p, url: r['url']!, username: r['user']!, password: r['password']!);
          }
        case CloudProvider.s3:
          final r = await showDialog<Map<String, String>>(context: context, builder: (_) => const _S3Dialog());
          if (r != null) {
            await _conn.connectS3(
                endpoint: r['endpoint']!, region: r['region']!, bucket: r['bucket']!, accessKey: r['ak']!, secretKey: r['sk']!);
          }
      }
      final accounts = _repo.list();
      final s = ref.read(backupSettingsProvider);
      if (s.accountId == null && accounts.isNotEmpty) {
        await ref.read(backupSettingsProvider.notifier).setAccount(accounts.last.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final accounts = _repo.list();
    final backupId = ref.watch(backupSettingsProvider).accountId;
    return Scaffold(
      appBar: AppBar(title: Text(t.cloudStorage)),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: Text(t.connectAccount)),
      body: accounts.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.cloud_outlined, size: 64),
                  const SizedBox(height: 16),
                  Text(t.noCloudAccounts, textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  Text(t.googleDriveRecommended, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                ]),
              ),
            )
          : ListView(padding: const EdgeInsets.only(bottom: 96), children: [
              for (final a in accounts)
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Column(children: [
                    ListTile(
                      leading: Icon(providerIcon(a.provider)),
                      title: Text(a.label),
                      subtitle: Text(a.provider == CloudProvider.supabase ? t.loloScanCloud : a.provider.label),
                      trailing: a.id == backupId ? Chip(label: Text(t.backupDestination)) : null,
                    ),
                    FutureBuilder<CloudQuota?>(
                      future: _q(a),
                      builder: (_, s) {
                        if (s.hasError) {
                          final expired = s.error is CloudAuthExpired;
                          return ListTile(
                            dense: true,
                            leading: Icon(expired ? Icons.lock_clock : Icons.error_outline, color: Theme.of(context).colorScheme.error),
                            title: Text(expired ? t.signInExpired : '${s.error}', maxLines: 2),
                            trailing: expired
                                ? TextButton(onPressed: () => _guard(() => _conn.reconnect(a)), child: Text(t.reconnect))
                                : null,
                          );
                        }
                        final q = s.data;
                        if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
                        if (q?.used == null) return ListTile(dense: true, title: Text(t.quotaUnknown));
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            if (q!.total != null) LinearProgressIndicator(value: q.used! / q.total!),
                            const SizedBox(height: 4),
                            Text(q.total == null
                                ? t.quotaUsed(formatBytes(q.used!))
                                : t.quotaUsedOf(formatBytes(q.used!), formatBytes(q.total!))),
                          ]),
                        );
                      },
                    ),
                    OverflowBar(alignment: MainAxisAlignment.end, children: [
                      TextButton(onPressed: () => context.push(Routes.cloudBrowse(a.id)), child: Text(t.browse)),
                      if (a.id != backupId)
                        TextButton(
                          onPressed: () => ref.read(backupSettingsProvider.notifier).setAccount(a.id),
                          child: Text(t.useForBackup),
                        ),
                      TextButton(
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (c) => AlertDialog(
                              title: Text(t.disconnect),
                              content: Text(t.disconnectBody),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.cancel)),
                                FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t.disconnect)),
                              ],
                            ),
                          );
                          if (ok != true) return;
                          await _guard(() => _conn.disconnect(a));
                          final s = ref.read(backupSettingsProvider);
                          if (s.accountId == a.id) await ref.read(backupSettingsProvider.notifier).setAccount(null);
                          if (s.syncAccountId == a.id) await ref.read(backupSettingsProvider.notifier).setSyncAccount(null);
                        },
                        child: Text(t.disconnect),
                      ),
                    ]),
                  ]),
                ),
            ]),
    );
  }
}

class _WebDavDialog extends StatefulWidget {
  const _WebDavDialog({required this.provider});
  final CloudProvider provider;
  @override
  State<_WebDavDialog> createState() => _WebDavDialogState();
}

class _WebDavDialogState extends State<_WebDavDialog> {
  final _url = TextEditingController(), _user = TextEditingController(), _pw = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final nc = widget.provider == CloudProvider.nextcloud;
    return AlertDialog(
      title: Text(widget.provider.label),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _url, keyboardType: TextInputType.url, decoration: InputDecoration(labelText: nc ? t.serverUrl : t.webdavUrl, hintText: 'https://')),
          TextField(controller: _user, decoration: InputDecoration(labelText: t.username)),
          TextField(controller: _pw, obscureText: true, decoration: InputDecoration(labelText: nc ? t.appPassword : t.password)),
          const SizedBox(height: 8),
          Text(t.httpsOnly, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(context, {'url': _url.text.trim(), 'user': _user.text.trim(), 'password': _pw.text}),
          child: Text(t.connectAccount),
        ),
      ],
    );
  }
}

class _S3Dialog extends StatefulWidget {
  const _S3Dialog();
  @override
  State<_S3Dialog> createState() => _S3DialogState();
}

class _S3DialogState extends State<_S3Dialog> {
  final _e = TextEditingController(text: 'https://s3.amazonaws.com'),
      _r = TextEditingController(text: 'us-east-1'),
      _b = TextEditingController(),
      _ak = TextEditingController(),
      _sk = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: const Text('S3-compatible'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _e, decoration: InputDecoration(labelText: t.endpoint)),
          TextField(controller: _r, decoration: InputDecoration(labelText: t.region)),
          TextField(controller: _b, decoration: InputDecoration(labelText: t.bucket)),
          TextField(controller: _ak, decoration: InputDecoration(labelText: t.accessKey)),
          TextField(controller: _sk, obscureText: true, decoration: InputDecoration(labelText: t.secretKey)),
          const SizedBox(height: 8),
          Text(t.s3KeyAdvice, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(context, {
            'endpoint': _e.text.trim(),
            'region': _r.text.trim(),
            'bucket': _b.text.trim(),
            'ak': _ak.text.trim(),
            'sk': _sk.text,
          }),
          child: Text(t.connectAccount),
        ),
      ],
    );
  }
}
