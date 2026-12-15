import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/account/account_screen.dart';
import '../../features/backup/presentation/backup_screen.dart';
import '../../features/cloud/presentation/cloud_browser_screen.dart';
import '../../features/cloud/presentation/cloud_center_screen.dart';
import '../../features/documents/presentation/document_detail_screen.dart';
import '../../features/documents/presentation/documents_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/migration/presentation/camscanner_guide_screen.dart';
import '../../features/migration/presentation/migration_center_screen.dart';
import '../../features/migration/presentation/migration_job_screen.dart';
import '../../features/migration/presentation/migration_wizard_screen.dart';
import '../../core/migration/import_plan.dart';
import '../../features/ocr/ocr_languages_screen.dart';
import '../../features/qr/qr_screen.dart';
import '../../features/scanner/domain/scan_mode.dart';
import '../../features/scanner/presentation/page_editor_screen.dart';
import '../../features/scanner/presentation/scanner_screen.dart';
import '../../features/settings/privacy_security_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/storage/storage_manager_screen.dart';
import '../../features/sync/presentation/sync_center_screen.dart';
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
  static const migrate = '/migrate';
  static const camScannerGuide = '/migrate/camscanner';
  static String migrationWizard({required String source, required String mode}) =>
      Uri(path: '/migrate/wizard', queryParameters: {'source': source, 'mode': mode}).toString();
  static String migrationJob(String id) => '/migrate/job/$id';
  static const cloud = '/cloud';
  static String cloudBrowse(String accountId, [String path = '']) =>
      Uri(path: '/cloud/browse/$accountId', queryParameters: path.isEmpty ? null : {'path': path}).toString();
  static const backup = '/backup';
  static const sync = '/sync';
  static const storage = '/storage';
  static const account = '/account';
  static const privacy = '/privacy';
  static const ocrLanguages = '/ocr-languages';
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
      GoRoute(path: Routes.migrate, builder: (_, _) => const MigrationCenterScreen()),
      GoRoute(path: Routes.camScannerGuide, builder: (_, _) => const CamScannerGuideScreen()),
      GoRoute(
        path: '/migrate/wizard',
        builder: (_, state) => MigrationWizardScreen(
          source: state.uri.queryParameters['source'] ?? 'other',
          mode: state.uri.queryParameters['mode'] ?? 'files',
          initial: state.extra is List<ImportSourceEntry> ? state.extra! as List<ImportSourceEntry> : const [],
        ),
      ),
      GoRoute(path: '/migrate/job/:id', builder: (_, state) => MigrationJobScreen(jobId: state.pathParameters['id']!)),
      GoRoute(path: Routes.cloud, builder: (_, _) => const CloudCenterScreen()),
      GoRoute(
        path: '/cloud/browse/:id',
        builder: (_, state) => CloudBrowserScreen(
          accountId: state.pathParameters['id']!,
          path: state.uri.queryParameters['path'] ?? '',
        ),
      ),
      GoRoute(path: Routes.backup, builder: (_, _) => const BackupScreen()),
      GoRoute(path: Routes.sync, builder: (_, _) => const SyncCenterScreen()),
      GoRoute(path: Routes.storage, builder: (_, _) => const StorageManagerScreen()),
      GoRoute(path: Routes.account, builder: (_, _) => const AccountScreen()),
      GoRoute(path: Routes.ocrLanguages, builder: (_, _) => const OcrLanguagesScreen()),
      GoRoute(path: Routes.privacy, builder: (_, _) => const PrivacySecurityScreen()),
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
