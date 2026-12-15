import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../settings/settings_controller.dart';

enum BackupSchedule { manual, afterScan, hourly, daily, weekly }

extension BackupScheduleX on BackupSchedule {
  Duration? get period => switch (this) {
        BackupSchedule.hourly => const Duration(hours: 1),
        BackupSchedule.daily => const Duration(days: 1),
        BackupSchedule.weekly => const Duration(days: 7),
        _ => null,
      };
}

/// Backup and sync preferences. The backup password itself is kept in the
/// keystore (needed for unattended encrypted backups), never in prefs.
class BackupSettings {
  const BackupSettings({
    this.accountId,
    this.schedule = BackupSchedule.manual,
    this.wifiOnly = true,
    this.chargingOnly = false,
    this.allowMobileData = false,
    this.encrypt = false,
    this.includeSignatures = false,
    this.keepSnapshots = 10,
    this.consented = false,
    this.syncAccountId,
    this.syncEnabled = false,
    this.syncFolders,
    this.syncDeletions = false,
  });

  final String? accountId;
  final BackupSchedule schedule;
  final bool wifiOnly;
  final bool chargingOnly;
  final bool allowMobileData;
  final bool encrypt;
  final bool includeSignatures;
  final int keepSnapshots;

  /// The user explicitly agreed to upload documents to their cloud account.
  final bool consented;
  final String? syncAccountId;
  final bool syncEnabled;
  final Set<String>? syncFolders;
  final bool syncDeletions;

  static BackupSettings read(SharedPreferences p) => BackupSettings(
        accountId: p.getString('backup.account'),
        schedule: BackupSchedule.values.asNameMap()[p.getString('backup.schedule')] ?? BackupSchedule.manual,
        wifiOnly: p.getBool('wifiOnly') ?? true,
        chargingOnly: p.getBool('backup.charging') ?? false,
        allowMobileData: p.getBool('backup.mobileData') ?? false,
        encrypt: p.getBool('backup.encrypt') ?? false,
        includeSignatures: p.getBool('backup.signatures') ?? false,
        keepSnapshots: p.getInt('backup.keep') ?? 10,
        consented: p.getBool('backup.consent') ?? false,
        syncAccountId: p.getString('sync.account'),
        syncEnabled: p.getBool('sync.enabled') ?? false,
        syncFolders: p.getStringList('sync.folders')?.toSet(),
        syncDeletions: p.getBool('sync.deletions') ?? false,
      );
}

class BackupSettingsController extends Notifier<BackupSettings> {
  SharedPreferences get _p => ref.read(sharedPrefsProvider);

  @override
  BackupSettings build() => BackupSettings.read(ref.watch(sharedPrefsProvider));

  void _reload() => state = BackupSettings.read(_p);

  Future<void> setAccount(String? id) async {
    id == null ? await _p.remove('backup.account') : await _p.setString('backup.account', id);
    _reload();
  }

  Future<void> setSchedule(BackupSchedule s) async {
    await _p.setString('backup.schedule', s.name);
    _reload();
  }

  Future<void> setBool(String key, bool v) async {
    await _p.setBool(key, v);
    _reload();
  }

  Future<void> setSyncAccount(String? id) async {
    id == null ? await _p.remove('sync.account') : await _p.setString('sync.account', id);
    _reload();
  }

  Future<void> setSyncFolders(Set<String>? ids) async {
    ids == null ? await _p.remove('sync.folders') : await _p.setStringList('sync.folders', ids.toList());
    _reload();
  }
}

final backupSettingsProvider = NotifierProvider<BackupSettingsController, BackupSettings>(BackupSettingsController.new);

/// Stable per-install id used to keep each device's backups apart.
String deviceIdOf(SharedPreferences p) {
  var id = p.getString('device.id');
  if (id == null) {
    id = 'android-${const Uuid().v4().substring(0, 8)}';
    p.setString('device.id', id);
  }
  return id;
}

final deviceIdProvider = Provider<String>((ref) => deviceIdOf(ref.watch(sharedPrefsProvider)));
