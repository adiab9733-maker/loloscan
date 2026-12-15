import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/providers.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/app_localizations.dart';
import '../application/import_runner.dart';
import '../application/migration_providers.dart';
import '../data/migration_store.dart';
import 'migration_wizard_screen.dart' show formatBytes;

/// Steps 12–14: live progress (pause, resume, cancel), integrity results and
/// the completion report with error log and retry.
class MigrationJobScreen extends ConsumerStatefulWidget {
  const MigrationJobScreen({super.key, required this.jobId});
  final String jobId;
  @override
  ConsumerState<MigrationJobScreen> createState() => _MigrationJobScreenState();
}

class _MigrationJobScreenState extends ConsumerState<MigrationJobScreen> {
  StreamSubscription<ImportProgress>? _sub;
  ImportProgress? _last;
  late MigrationJob _job;

  MigrationService get _svc => ref.read(migrationServiceProvider);

  @override
  void initState() {
    super.initState();
    _job = _svc.store.job(widget.jobId)!;
    _sub = _svc.progress.listen((pr) {
      if (pr.job.id != widget.jobId || !mounted) return;
      setState(() {
        _last = pr;
        _job = pr.job;
      });
      if (pr.lowStorage != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppLocalizations.of(context).lowStorageWarning(formatBytes(pr.lowStorage!.neededBytes)))));
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  bool get _running => _svc.running && _svc.activeJobId == widget.jobId;

  void _resume() {
    unawaited(_svc.run(widget.jobId, sourceApp: _job.source));
    setState(() {});
  }

  Future<void> _shareLog() async {
    final items = _svc.store.items(widget.jobId);
    final b = StringBuffer('LoloScan migration ${_job.id}\n${_job.createdAt.toIso8601String()} · ${_job.source}\n\n');
    for (final i in items) {
      b.writeln('${i.status.name}\t${i.relPath}${i.error == null ? '' : '\t${i.error}'}');
    }
    final f = File(p.join(ref.read(appStorageProvider).exports.path, 'migration_${_job.id.substring(0, 8)}.txt'));
    await f.writeAsString(b.toString());
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final j = _job;
    final done = j.status == JobStatus.completed || j.status == JobStatus.cancelled;
    final failed = done || !_running ? _svc.store.items(widget.jobId, status: ItemStatus.failed) : const <MigrationItem>[];
    final frac = _last?.fraction ?? (j.total == 0 ? 1.0 : j.processed / j.total);

    return Scaffold(
      appBar: AppBar(title: Text(done ? t.migrationReport : t.migrating), actions: [
        IconButton(tooltip: t.errorLog, icon: const Icon(Icons.receipt_long_outlined), onPressed: _shareLog),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        LinearProgressIndicator(value: _running && _last == null ? null : frac),
        const SizedBox(height: 8),
        Text(t.importProgressCounts(j.processed, j.total)),
        if (_running && _last?.current != null)
          Text(_last!.current!, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 16),
        Card(
          child: Column(children: [
            ListTile(leading: const Icon(Icons.check_circle_outline), title: Text(t.importedCount(j.imported))),
            ListTile(leading: const Icon(Icons.copy_all_outlined), title: Text(t.duplicatesSkippedCount(j.duplicates))),
            ListTile(leading: const Icon(Icons.block), title: Text(t.skippedCount(j.skipped))),
            ListTile(leading: const Icon(Icons.error_outline), title: Text(t.failedCount(j.failed))),
            ListTile(leading: const Icon(Icons.verified_outlined), title: Text(t.integrityVerified), subtitle: Text(t.integrityVerifiedBody)),
            ListTile(leading: const Icon(Icons.description_outlined), title: Text('${t.pagesLabel}: ${j.pages} · ${formatBytes(j.bytes)}')),
          ]),
        ),
        const SizedBox(height: 16),
        if (_running)
          Row(children: [
            Expanded(child: OutlinedButton.icon(icon: const Icon(Icons.pause), label: Text(t.pause), onPressed: _svc.pause)),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.stop),
                label: Text(t.cancel),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      content: Text(t.cancelMigrationBody),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.back)),
                        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t.cancel)),
                      ],
                    ),
                  );
                  if (ok == true) _svc.cancel();
                },
              ),
            ),
          ])
        else if (j.resumable)
          FilledButton.icon(icon: const Icon(Icons.play_arrow), label: Text(t.resume), onPressed: _svc.running ? null : _resume),
        if (!_running && failed.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(t.failedFiles, style: Theme.of(context).textTheme.titleMedium),
          for (final f in failed.take(100))
            ListTile(
              dense: true,
              leading: const Icon(Icons.error_outline),
              title: Text(f.relPath),
              subtitle: Text(f.error == 'password_required' ? t.passwordRequiredHint : (f.error ?? '')),
            ),
          OutlinedButton.icon(
            icon: const Icon(Icons.refresh),
            label: Text(t.retryFailed),
            onPressed: () {
              if (_svc.store.requeueFailed(widget.jobId) > 0) _resume();
            },
          ),
        ],
        if (done) ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.folder_open),
            label: Text(t.openLibrary),
            onPressed: () {
              _svc.cleanStagingIfIdle();
              context.go(Routes.documents);
            },
          ),
        ],
      ]),
    );
  }
}
