import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/migration/source_apps.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/app_localizations.dart';
import '../application/migration_providers.dart';
import '../data/migration_store.dart';

/// Hub for every way documents come into LoloScan from elsewhere.
class MigrationCenterScreen extends ConsumerStatefulWidget {
  const MigrationCenterScreen({super.key});
  @override
  ConsumerState<MigrationCenterScreen> createState() => _MigrationCenterScreenState();
}

class _MigrationCenterScreenState extends ConsumerState<MigrationCenterScreen> {
  late List<MigrationJob> _jobs;

  @override
  void initState() {
    super.initState();
    // Jobs left "running" by a killed app become resumable.
    if (!ref.read(migrationServiceProvider).running) ref.read(migrationStoreProvider).recoverInterrupted();
    _jobs = _load();
  }

  List<MigrationJob> _load() => ref.read(migrationStoreProvider).jobs();

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final paused = _jobs.where((j) => j.resumable).toList();
    return Scaffold(
      appBar: AppBar(title: Text(t.migrationCenter)),
      body: RefreshIndicator(
        onRefresh: () async => setState(() => _jobs = _load()),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (paused.isNotEmpty)
            Card(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: ListTile(
                leading: const Icon(Icons.pause_circle_outline),
                title: Text(t.interruptedImport),
                subtitle: Text(t.importProgressCounts(paused.first.processed, paused.first.total)),
                trailing: FilledButton(
                  onPressed: () => context.push(Routes.migrationJob(paused.first.id)).then((_) => setState(() => _jobs = _load())),
                  child: Text(t.resume),
                ),
              ),
            ),
          _BigCard(
            icon: Icons.move_down,
            title: t.importFromCamScanner,
            body: t.importFromCamScannerBody,
            onTap: () => context.push(Routes.camScannerGuide).then((_) => setState(() => _jobs = _load())),
          ),
          _BigCard(
            icon: Icons.apps,
            title: t.importFromOtherApps,
            body: t.importFromOtherAppsBody,
            onTap: () => _otherApps(context),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ActionChip(
              avatar: const Icon(Icons.file_open_outlined),
              label: Text(t.chooseFiles),
              onPressed: () => _wizard(context, 'other', 'files'),
            ),
            ActionChip(
              avatar: const Icon(Icons.folder_open),
              label: Text(t.chooseFolder),
              onPressed: () => _wizard(context, 'other', 'folder'),
            ),
            ActionChip(
              avatar: const Icon(Icons.folder_zip_outlined),
              label: Text(t.importZip),
              onPressed: () => _wizard(context, 'other', 'files'),
            ),
            ActionChip(
              avatar: const Icon(Icons.cloud_download_outlined),
              label: Text(t.fromCloudStorage),
              onPressed: () => context.push(Routes.cloud),
            ),
          ]),
          const SizedBox(height: 24),
          Text(t.migrationHistory, style: Theme.of(context).textTheme.titleMedium),
          if (_jobs.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(t.noMigrationsYet))
          else
            for (final j in _jobs)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(_statusIcon(j.status)),
                title: Text('${_sourceLabel(j.source)} · ${DateFormat.yMMMd(t.localeName).add_Hm().format(j.createdAt)}'),
                subtitle: Text(t.importSummary(j.imported, j.duplicates, j.failed, j.skipped)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(Routes.migrationJob(j.id)).then((_) => setState(() => _jobs = _load())),
              ),
        ]),
      ),
    );
  }

  static String _sourceLabel(String s) => SourceApp.values.asNameMap()[s]?.label ?? s;

  static IconData _statusIcon(JobStatus s) => switch (s) {
        JobStatus.completed => Icons.check_circle_outline,
        JobStatus.paused || JobStatus.planned => Icons.pause_circle_outline,
        JobStatus.running => Icons.sync,
        JobStatus.cancelled => Icons.cancel_outlined,
        JobStatus.failed => Icons.error_outline,
      };

  void _wizard(BuildContext context, String source, String mode) =>
      context.push(Routes.migrationWizard(source: source, mode: mode)).then((_) => setState(() => _jobs = _load()));

  void _otherApps(BuildContext context) {
    final t = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(padding: const EdgeInsets.all(16), child: Text(t.otherAppsNote)),
          for (final app in SourceApp.values.where((a) => a != SourceApp.camScanner))
            ListTile(
              leading: const Icon(Icons.document_scanner_outlined),
              title: Text(app == SourceApp.other ? t.otherScannerApp : app.label),
              subtitle: Text(t.exportThenImport),
              onTap: () {
                Navigator.pop(ctx);
                showDialog<void>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: Text(app == SourceApp.other ? t.otherScannerApp : app.label),
                    content: Text(t.genericExportSteps),
                    actions: [
                      TextButton(
                        onPressed: () {
                          Navigator.pop(d);
                          _wizard(context, app.name, 'folder');
                        },
                        child: Text(t.chooseFolder),
                      ),
                      FilledButton(
                        onPressed: () {
                          Navigator.pop(d);
                          _wizard(context, app.name, 'files');
                        },
                        child: Text(t.chooseFiles),
                      ),
                    ],
                  ),
                );
              },
            ),
        ]),
      ),
    );
  }
}

class _BigCard extends StatelessWidget {
  const _BigCard({required this.icon, required this.title, required this.body, required this.onTap});
  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              CircleAvatar(radius: 26, child: Icon(icon, size: 28)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(body, style: Theme.of(context).textTheme.bodySmall),
                ]),
              ),
              const Icon(Icons.chevron_right),
            ]),
          ),
        ),
      );
}
