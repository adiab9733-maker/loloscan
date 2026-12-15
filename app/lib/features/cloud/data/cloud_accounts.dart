import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import '../../../core/cloud/cloud_store.dart';
import '../../documents/data/library_database.dart';

/// Secrets (OAuth refresh tokens, app passwords, S3 secret keys) live only in
/// the platform keystore: Android Keystore-backed encrypted storage, iOS
/// Keychain. SQLite holds non-secret settings (server URL, user name, bucket).
abstract class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class KeystoreSecretStore implements SecretStore {
  const KeystoreSecretStore();
  static const _s = FlutterSecureStorage();
  @override
  Future<String?> read(String key) => _s.read(key: key);
  @override
  Future<void> write(String key, String value) => _s.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _s.delete(key: key);
}

class MemorySecretStore implements SecretStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

class CloudAccount {
  const CloudAccount({
    required this.id,
    required this.provider,
    required this.label,
    required this.config,
    required this.createdAt,
    this.lastUsedAt,
  });

  final String id;
  final CloudProvider provider;
  final String label;
  final Map<String, dynamic> config;
  final DateTime createdAt;
  final DateTime? lastUsedAt;

  /// Folder inside the account that receives backups (customisable).
  String get backupFolder => config['backupFolder'] as String? ?? 'Backups';
}

class CloudAccountsRepository {
  CloudAccountsRepository(this._ldb, this._secrets);
  final LibraryDatabase _ldb;
  final SecretStore _secrets;
  static const _uuid = Uuid();

  static String _key(String accountId, String name) => 'cloud.$accountId.$name';

  List<CloudAccount> list() => _ldb.db
      .select('SELECT * FROM cloud_accounts ORDER BY created_at')
      .map((r) => CloudAccount(
            id: r['id'] as String,
            provider: CloudProvider.values.asNameMap()[r['provider']] ?? CloudProvider.webdav,
            label: r['label'] as String,
            config: jsonDecode(r['config_json'] as String) as Map<String, dynamic>,
            createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
            lastUsedAt: r['last_used_at'] == null ? null : DateTime.fromMillisecondsSinceEpoch(r['last_used_at'] as int),
          ))
      .toList();

  CloudAccount? get(String id) => list().where((a) => a.id == id).firstOrNull;

  Future<CloudAccount> add(CloudProvider provider, String label, Map<String, dynamic> config,
      {Map<String, String> secrets = const {}}) async {
    final id = _uuid.v4();
    for (final e in secrets.entries) {
      await _secrets.write(_key(id, e.key), e.value);
    }
    _ldb.db.execute('INSERT INTO cloud_accounts(id, provider, label, config_json, created_at) VALUES (?,?,?,?,?)',
        [id, provider.name, label, jsonEncode(config), DateTime.now().millisecondsSinceEpoch]);
    return get(id)!;
  }

  void updateConfig(String id, Map<String, dynamic> config) =>
      _ldb.db.execute('UPDATE cloud_accounts SET config_json = ? WHERE id = ?', [jsonEncode(config), id]);

  void touch(String id) => _ldb.db
      .execute('UPDATE cloud_accounts SET last_used_at = ? WHERE id = ?', [DateTime.now().millisecondsSinceEpoch, id]);

  Future<String?> secret(String id, String name) => _secrets.read(_key(id, name));
  Future<void> setSecret(String id, String name, String value) => _secrets.write(_key(id, name), value);

  /// Removes the account and every stored secret. Cloud files are left in
  /// place: disconnecting never deletes the user's backups.
  Future<void> remove(String id, {Iterable<String> secretNames = const ['refresh', 'access', 'password', 'secretKey', 'expires']}) async {
    for (final n in secretNames) {
      await _secrets.delete(_key(id, n));
    }
    _ldb.db.execute('DELETE FROM cloud_accounts WHERE id = ?', [id]);
    _ldb.db.execute('DELETE FROM sync_records WHERE account_id = ?', [id]);
  }
}
