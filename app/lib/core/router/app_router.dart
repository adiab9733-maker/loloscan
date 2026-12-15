import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/documents/presentation/document_detail_screen.dart';
import '../../features/documents/presentation/documents_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/qr/qr_screen.dart';
import '../../features/scanner/domain/scan_mode.dart';
import '../../features/scanner/presentation/page_editor_screen.dart';
import '../../features/scanner/presentation/scanner_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/tools/tools_screen.dart';
import '../../shared/widgets/app_shell.dart';

abstract final class Routes {
  static const home = '/';
  static const documents = '/documents';
  static const tools = '/tools';
  static const profile = '/profile';
  static const scan = '/scan';
  static const qr = '/qr';
  static String document(String id) => '/doc/$id';
  static String editPage(String docId, String pageId) => '/doc/$docId/page/$pageId';
}

final rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: Routes.home,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(
              routes: [GoRoute(path: Routes.documents, builder: (_, _) => const DocumentsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.tools, builder: (_, _) => const ToolsScreen())]),
          StatefulShellBranch(
              routes: [GoRoute(path: Routes.profile, builder: (_, _) => const SettingsScreen())]),
        ],
      ),
      GoRoute(
        path: Routes.scan,
        pageBuilder: (_, state) => MaterialPage(
          fullscreenDialog: true,
          child: ScannerScreen(
            mode: ScanMode.values.asNameMap()[state.uri.queryParameters['mode']] ?? ScanMode.document,
            appendTo: state.uri.queryParameters['append'],
            resumeSessionId: state.uri.queryParameters['resume'],
          ),
        ),
      ),
      GoRoute(path: Routes.qr, builder: (_, _) => const QrScreen()),
      GoRoute(
        path: '/doc/:id',
        builder: (_, state) => DocumentDetailScreen(documentId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'page/:pageId',
            builder: (_, state) => PageEditorScreen(
              documentId: state.pathParameters['id']!,
              pageId: state.pathParameters['pageId']!,
            ),
          ),
        ],
      ),
    ],
  );
});
