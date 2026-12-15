import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../l10n/app_localizations.dart';

/// Guided, authorised transfer from CamScanner. LoloScan cannot (and will
/// not try to) read CamScanner's private storage or log in to its account:
/// the user exports or shares documents, LoloScan imports the files.
class CamScannerGuideScreen extends StatelessWidget {
  const CamScannerGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    Widget step(int n, String title, String body) => ListTile(
          leading: CircleAvatar(child: Text('$n')),
          title: Text(title),
          subtitle: Text(body),
        );
    return Scaffold(
      appBar: AppBar(title: Text(t.importFromCamScanner)),
      body: ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Card(
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                const Icon(Icons.verified_user_outlined),
                const SizedBox(width: 12),
                Expanded(child: Text(t.camScannerSafety)),
              ]),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(t.methodShare, style: Theme.of(context).textTheme.titleMedium),
        ),
        step(1, t.csShare1Title, t.csShare1Body),
        step(2, t.csShare2Title, t.csShare2Body),
        step(3, t.csShare3Title, t.csShare3Body),
        const Divider(height: 32),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(t.methodExportFolder, style: Theme.of(context).textTheme.titleMedium),
        ),
        step(1, t.csFolder1Title, t.csFolder1Body),
        step(2, t.csFolder2Title, t.csFolder2Body),
        step(3, t.csFolder3Title, t.csFolder3Body),
        const Divider(height: 32),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(t.methodCloud, style: Theme.of(context).textTheme.titleMedium),
        ),
        step(1, t.csCloud1Title, t.csCloud1Body),
        step(2, t.csCloud2Title, t.csCloud2Body),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            FilledButton.icon(
              icon: const Icon(Icons.folder_open),
              label: Text(t.chooseCamScannerFolder),
              onPressed: () => context.push(Routes.migrationWizard(source: 'camScanner', mode: 'folder')),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.file_open_outlined),
              label: Text(t.chooseExportedFiles),
              onPressed: () => context.push(Routes.migrationWizard(source: 'camScanner', mode: 'files')),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              icon: const Icon(Icons.cloud_outlined),
              label: Text(t.fromCloudStorage),
              onPressed: () => context.push(Routes.cloud),
            ),
          ]),
        ),
      ]),
    );
  }
}
