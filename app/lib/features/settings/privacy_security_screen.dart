import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../l10n/app_localizations.dart';
import '../backup/application/background_jobs.dart';
import '../backup/application/backup_settings.dart';
import '../cloud/application/cloud_connector.dart';
import 'settings_controller.dart';

/// Privacy & Security: one place that says what leaves the device and lets
/// the user withdraw consent. Withdrawing cloud consent stops scheduled
/// backup and sync immediately; nothing already in the user's cloud is
/// deleted by LoloScan.
class PrivacySecurityScreen extends ConsumerWidget {
  const PrivacySecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final s = ref.watch(settingsProvider);
    final c = ref.read(settingsProvider.notifier);
    final b = ref.watch(backupSettingsProvider);
    final bc = ref.read(backupSettingsProvider.notifier);
    final accounts = ref.watch(cloudAccountsProvider).list();

    Future<void> setCloudConsent(bool v) async {
      if (!v) {
        await bc.setBool('sync.enabled', false);
      }
      await bc.setBool('backup.consent', v);
      await BackgroundJobs.reschedule(ref.read(backupSettingsProvider));
    }

    Future<void> disconnectAll() async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(t.disconnectAll),
          content: Text(t.disconnectAllBody),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t.cancel)),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(t.disconnectAll)),
          ],
        ),
      );
      if (ok != true) return;
      final conn = ref.read(cloudConnectorProvider);
      for (final a in accounts) {
        await conn.disconnect(a);
      }
      await setCloudConsent(false);
      ref.invalidate(cloudAccountsProvider);
    }

    return Scaffold(
      appBar: AppBar(title: Text(t.privacySecurity)),
      body: ListView(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.phone_android),
                  const SizedBox(width: 8),
                  Expanded(child: Text(t.localFirstTitle, style: Theme.of(context).textTheme.titleMedium)),
                ]),
                const SizedBox(height: 8),
                Text(t.localFirstBody),
              ]),
            ),
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.cloud_upload_outlined),
          title: Text(t.cloudConsentTitle),
          subtitle: Text(t.cloudConsentWithdrawBody),
          value: b.consented,
          onChanged: setCloudConsent,
        ),
        SwitchListTile(
          secondary: const Icon(Icons.auto_awesome),
          title: Text(t.aiConsent),
          subtitle: Text(t.aiConsentBody),
          value: s.aiConsent,
          onChanged: c.setAiConsent,
        ),
        ListTile(
          leading: Icon(b.encrypt ? Icons.lock_outline : Icons.lock_open_outlined),
          title: Text(t.encryptBackups),
          subtitle: Text(b.encrypt ? t.encryptionOn : t.encryptionOff),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.backup),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.screenshot_monitor),
          title: Text(t.screenshotProtection),
          value: s.screenshotProtection,
          onChanged: c.setScreenshotProtection,
        ),
        ListTile(
          leading: const Icon(Icons.key_outlined),
          title: Text(t.credentialsStorage),
          subtitle: Text(t.credentialsStorageBody),
        ),
        ListTile(
          leading: const Icon(Icons.link_off),
          title: Text(t.disconnectAll),
          subtitle: Text(t.accountsCount(accounts.length)),
          onTap: accounts.isEmpty ? null : disconnectAll,
        ),
        ListTile(
          leading: const Icon(Icons.policy_outlined),
          title: Text(t.whatLeavesDevice),
          subtitle: Text(t.whatLeavesDeviceBody),
          isThreeLine: true,
        ),
      ]),
    );
  }
}
