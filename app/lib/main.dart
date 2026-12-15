import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/providers.dart';
import 'features/backup/application/background_jobs.dart';
import 'features/settings/settings_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final support = await getApplicationSupportDirectory();
  final root = Directory(p.join(support.path, 'loloscan'));
  // Pre-rebrand builds stored data under 'waraqa'. Move it once so documents,
  // the library database and settings survive the rename.
  final legacy = Directory(p.join(support.path, 'waraqa'));
  if (!root.existsSync() && legacy.existsSync()) legacy.renameSync(root.path);
  root.createSync(recursive: true);
  final prefs = await SharedPreferences.getInstance();

  // Cloud is optional: guest mode and every offline feature work without it.
  if (AppConfig.cloudConfigured) {
    await Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabaseAnonKey);
  }

  // WorkManager for scheduled backup/sync. A failure here must never stop
  // the app from opening; backups then simply run when opened manually.
  try {
    await BackgroundJobs.init();
  } catch (e) {
    debugPrint('Background jobs unavailable: $e');
  }

  runApp(ProviderScope(
    overrides: [
      appStorageProvider.overrideWithValue(AppStorage(root)),
      sharedPrefsProvider.overrideWithValue(prefs),
    ],
    child: const LoloScanApp(),
  ));
}
