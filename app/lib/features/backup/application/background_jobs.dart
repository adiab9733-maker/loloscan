import 'dart:io';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';

import '../../../core/cloud/cloud_store.dart';
import '../../../core/config/app_config.dart';
import '../../cloud/application/cloud_connector.dart';
import '../../cloud/data/cloud_accounts.dart';
import '../../documents/data/library_database.dart';
import '../../sync/application/sync_engine.dart';
import 'backup_settings.dart';
import 'cloud_backup.dart';

const appVersion = '1.3.2';
const _backupTask = 'loloscan.backup';
const _syncTask = 'loloscan.sync';

/// Entry point WorkManager calls in a background isolate.
@pragma('vm:entry-point')
void backgroundDispatcher() {
  Workmanager().executeTask((task, input) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    try {
      await BackgroundJobs.runTask(task);
      return true;
    } on CloudAuthExpired {
      await BackupNotifications.show(BackupNotifications.authExpired);
      return true; // retrying won't help until the user signs in again
    } on MassDeletionBlocked {
      await BackupNotifications.show(BackupNotifications.massDelete);
      return true;
    } catch (_) {
      await BackupNotifications.show(task == _syncTask ? BackupNotifications.syncFailed : BackupNotifications.backupFailed);
      return false; // WorkManager retries with backoff
    }
  });
}

/// Small bilingual notification helper usable without a BuildContext.
abstract final class BackupNotifications {
  static const backupFailed = ('LoloScan backup failed', 'فشل النسخ الاحتياطي في لولو سكان', 'It will retry automatically.', 'ستُعاد المحاولة تلقائياً.');
  static const syncFailed = ('LoloScan sync failed', 'فشلت المزامنة في لولو سكان', 'It will retry automatically.', 'ستُعاد المحاولة تلقائياً.');
  static const authExpired = ('Cloud sign-in expired', 'انتهت صلاحية تسجيل الدخول السحابي', 'Open LoloScan › Cloud Storage to reconnect.', 'افتح لولو سكان › التخزين السحابي لإعادة الربط.');
  static const quotaLow = ('Cloud storage almost full', 'مساحة التخزين السحابي توشك على الامتلاء', 'Backups may stop soon.', 'قد يتوقف النسخ الاحتياطي قريباً.');
  static const massDelete = ('Sync paused', 'تم إيقاف المزامنة مؤقتاً', 'Many deletions need your confirmation in Sync Center.', 'عمليات حذف كثيرة تحتاج تأكيدك في مركز المزامنة.');

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> show((String, String, String, String) m) async {
    if (!_ready) {
      await _plugin.initialize(
          settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
      _ready = true;
    }
    final prefs = await SharedPreferences.getInstance();
    final ar = (prefs.getString('locale') ?? Platform.localeName).startsWith('ar');
    await _plugin.show(
      id: m.$1.hashCode,
      title: ar ? m.$2 : m.$1,
      body: ar ? m.$4 : m.$3,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails('backup', 'Backup & sync', importance: Importance.defaultImportance),
      ),
    );
  }
}

abstract final class BackgroundJobs {
  static Future<void> init() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    await Workmanager().initialize(backgroundDispatcher);
  }

  static Constraints _constraints(BackupSettings s) => Constraints(
        networkType: s.wifiOnly && !s.allowMobileData ? NetworkType.unmetered : NetworkType.connected,
        requiresCharging: s.chargingOnly,
        requiresBatteryNotLow: true,
        requiresStorageNotLow: true,
      );

  /// Re-registers periodic work after any settings change. Android decides
  /// the exact run time within the period (Doze, battery optimisation).
  static Future<void> reschedule(BackupSettings s) async {
    if (!Platform.isAndroid) return;
    final period = s.schedule.period;
    if (s.accountId != null && s.consented && period != null) {
      await Workmanager().registerPeriodicTask(_backupTask, _backupTask,
          frequency: period,
          constraints: _constraints(s),
          existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
          backoffPolicy: BackoffPolicy.exponential,
          backoffPolicyDelay: const Duration(minutes: 5));
    } else {
      await Workmanager().cancelByUniqueName(_backupTask);
    }
    if (s.syncEnabled && s.syncAccountId != null && s.consented) {
      await Workmanager().registerPeriodicTask(_syncTask, _syncTask,
          frequency: const Duration(minutes: 30),
          constraints: _constraints(s),
          existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
          backoffPolicy: BackoffPolicy.exponential,
          backoffPolicyDelay: const Duration(minutes: 5));
    } else {
      await Workmanager().cancelByUniqueName(_syncTask);
    }
  }

  /// "Immediately after scanning": a one-off run as soon as constraints allow.
  static Future<void> afterLibraryChange(BackupSettings s) async {
    if (!Platform.isAndroid || !s.consented) return;
    if (s.schedule == BackupSchedule.afterScan && s.accountId != null) {
      await Workmanager().registerOneOffTask('$_backupTask.now', _backupTask,
          initialDelay: const Duration(minutes: 1),
          constraints: _constraints(s),
          existingWorkPolicy: ExistingWorkPolicy.replace);
    }
    if (s.syncEnabled && s.syncAccountId != null) {
      await Workmanager().registerOneOffTask('$_syncTask.now', _syncTask,
          initialDelay: const Duration(seconds: 30),
          constraints: _constraints(s),
          existingWorkPolicy: ExistingWorkPolicy.replace);
    }
  }

  static Future<void> runTask(String task) async {
    final support = await getApplicationSupportDirectory();
    final root = Directory(p.join(support.path, 'loloscan'));
    final prefs = await SharedPreferences.getInstance();
    final s = BackupSettings.read(prefs);
    if (!s.consented) return;
    if (AppConfig.cloudConfigured) {
      try {
        await Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabaseAnonKey);
      } catch (_) {}
    }
    final ldb = LibraryDatabase.open(p.join(root.path, 'library.sqlite'));
    try {
      final repo = CloudAccountsRepository(ldb, const KeystoreSecretStore());
      final connector = CloudConnector(repo);
      if (task.startsWith(_backupTask)) {
        final acc = s.accountId == null ? null : repo.get(s.accountId!);
        if (acc == null) return;
        final store = await connector.storeFor(acc);
        final password = s.encrypt ? await const KeystoreSecretStore().read('backup.password') : null;
        final svc = CloudBackupService(ldb: ldb, root: root, deviceId: deviceIdOf(prefs), appVersion: appVersion);
        await svc.run(store,
            accountId: acc.id,
            folder: acc.backupFolder,
            password: password,
            includeSignatures: s.includeSignatures,
            trigger: 'scheduled');
        await svc.prune(store, acc.id, acc.backupFolder, keep: s.keepSnapshots, password: password);
        repo.touch(acc.id);
        final q = await store.quota().catchError((_) => null);
        if (q?.free != null && q!.total != null && q.free! < q.total! * 0.05) await BackupNotifications.show(BackupNotifications.quotaLow);
      } else if (task.startsWith(_syncTask)) {
        final acc = s.syncAccountId == null ? null : repo.get(s.syncAccountId!);
        if (acc == null || !s.syncEnabled) return;
        final store = await connector.storeFor(acc);
        await SyncEngine(ldb: ldb, root: root, deviceId: deviceIdOf(prefs)).sync(store,
            accountId: acc.id, o: SyncOptions(folderIds: s.syncFolders, propagateDeletions: s.syncDeletions));
      }
    } finally {
      ldb.close();
    }
  }
}
