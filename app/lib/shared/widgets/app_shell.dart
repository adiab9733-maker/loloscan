import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../l10n/app_localizations.dart';

/// Bottom navigation: Home, Documents, [Scan], Tools, Profile. Scan is a
/// raised centre button that opens the camera full-screen.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    // Navigation bar indexes: 0 home, 1 docs, 2 scan, 3 tools, 4 profile.
    final navIndex = shell.currentIndex >= 2 ? shell.currentIndex + 1 : shell.currentIndex;
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navIndex,
        onDestinationSelected: (i) {
          HapticFeedback.selectionClick();
          if (i == 2) {
            context.push(Routes.scan);
            return;
          }
          final branch = i > 2 ? i - 1 : i;
          shell.goBranch(branch, initialLocation: branch == shell.currentIndex);
        },
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: t.navHome),
          NavigationDestination(
              icon: const Icon(Icons.folder_outlined), selectedIcon: const Icon(Icons.folder), label: t.navDocuments),
          NavigationDestination(
            icon: Container(
              width: 56,
              height: 40,
              decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(20)),
              child: Icon(Icons.document_scanner, color: scheme.onPrimary),
            ),
            label: t.navScan,
          ),
          NavigationDestination(
              icon: const Icon(Icons.handyman_outlined), selectedIcon: const Icon(Icons.handyman), label: t.navTools),
          NavigationDestination(
              icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: t.navProfile),
        ],
      ),
    );
  }
}
