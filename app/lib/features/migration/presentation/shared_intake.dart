import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/platform/files_bridge.dart';
import '../../../core/router/app_router.dart';

/// Opens the migration wizard when another app (CamScanner, Files, a mail
/// app...) shares PDFs, images or ZIPs to LoloScan, at launch or while the
/// app is running. Nothing is imported until the user confirms the plan.
class SharedIntake extends ConsumerStatefulWidget {
  const SharedIntake({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<SharedIntake> createState() => _SharedIntakeState();
}

class _SharedIntakeState extends ConsumerState<SharedIntake> {
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    if (!FilesBridge.instance.supported) return;
    _sub = FilesBridge.instance.sharedFilesArrived.listen((_) => _take());
    WidgetsBinding.instance.addPostFrameCallback((_) => _take());
  }

  Future<void> _take() async {
    final entries = await FilesBridge.instance.takeSharedFiles();
    if (entries.isEmpty || !mounted) return;
    unawaited(ref.read(routerProvider).push(Routes.migrationWizard(source: 'other', mode: 'shared'), extra: entries));
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
