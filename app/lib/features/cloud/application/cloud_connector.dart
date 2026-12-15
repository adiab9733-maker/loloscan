import 'dart:convert';

import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../core/cloud/authed_http.dart';
import '../../../core/cloud/box_store.dart';
import '../../../core/cloud/cloud_store.dart';
import '../../../core/cloud/dropbox_store.dart';
import '../../../core/cloud/google_drive_store.dart';
import '../../../core/cloud/onedrive_store.dart';
import '../../../core/cloud/s3_store.dart';
import '../../../core/cloud/supabase_store.dart';
import '../../../core/cloud/webdav_store.dart';
import '../../../core/config/app_config.dart';
import '../../../core/providers.dart';
import '../data/cloud_accounts.dart';

/// Why a provider can't be connected in this build (shown instead of a
/// button that would pretend to work).
String? providerUnavailableReason(CloudProvider p) => switch (p) {
      CloudProvider.googleDrive => AppConfig.googleDriveEnabled ? null : 'disabled',
      CloudProvider.oneDrive => AppConfig.oneDriveClientId.isEmpty ? 'LOLOSCAN_ONEDRIVE_CLIENT_ID' : null,
      CloudProvider.dropbox => AppConfig.dropboxAppKey.isEmpty ? 'LOLOSCAN_DROPBOX_APP_KEY' : null,
      CloudProvider.box =>
        AppConfig.boxClientId.isEmpty || !AppConfig.apiConfigured ? 'LOLOSCAN_BOX_CLIENT_ID + LOLOSCAN_API_URL' : null,
      CloudProvider.supabase => AppConfig.cloudConfigured ? null : 'SUPABASE_URL',
      _ => null,
    };

class _OAuthSpec {
  const _OAuthSpec(this.clientId, this.authorize, this.token, this.scopes, {this.extra = const {}});
  final String clientId;
  final String authorize;
  final String token;
  final List<String> scopes;
  final Map<String, String> extra;
}

_OAuthSpec _spec(CloudProvider p) => switch (p) {
      CloudProvider.oneDrive => const _OAuthSpec(
          AppConfig.oneDriveClientId,
          'https://login.microsoftonline.com/common/oauth2/v2.0/authorize',
          'https://login.microsoftonline.com/common/oauth2/v2.0/token',
          ['Files.ReadWrite.AppFolder', 'User.Read', 'offline_access'],
        ),
      CloudProvider.dropbox => const _OAuthSpec(
          AppConfig.dropboxAppKey,
          'https://www.dropbox.com/oauth2/authorize',
          'https://api.dropboxapi.com/oauth2/token',
          [],
          extra: {'token_access_type': 'offline'},
        ),
      CloudProvider.box => const _OAuthSpec(
          AppConfig.boxClientId,
          'https://account.box.com/api/oauth2/authorize',
          '', // exchanged by the LoloScan API: Box requires a client secret
          [],
        ),
      _ => throw ArgumentError(p),
    };

/// Access token cached in memory, refresh token in the keystore.
class _StoredOAuthTokens implements TokenSource {
  _StoredOAuthTokens(this.account, this.repo, this.provider);
  final CloudAccount account;
  final CloudAccountsRepository repo;
  final CloudProvider provider;
  String? _access;
  DateTime? _expires;

  @override
  Future<String> accessToken({bool refresh = false}) async {
    if (!refresh && _access != null && (_expires == null || _expires!.isAfter(DateTime.now().add(const Duration(minutes: 1))))) {
      return _access!;
    }
    final rt = await repo.secret(account.id, 'refresh');
    if (rt == null) throw const CloudAuthExpired('no refresh token');
    final spec = _spec(provider);
    try {
      final Map<String, dynamic> t;
      if (provider == CloudProvider.box) {
        t = await _backendToken({'grant_type': 'refresh_token', 'refresh_token': rt});
      } else {
        final r = await const FlutterAppAuth().token(TokenRequest(spec.clientId, AppConfig.oauthRedirect,
            refreshToken: rt,
            scopes: spec.scopes,
            serviceConfiguration: AuthorizationServiceConfiguration(
                authorizationEndpoint: spec.authorize, tokenEndpoint: spec.token)));
        t = {'access_token': r.accessToken, 'refresh_token': r.refreshToken, 'expires_at': r.accessTokenExpirationDateTime};
      }
      _access = t['access_token'] as String?;
      _expires = t['expires_at'] as DateTime?;
      final newRt = t['refresh_token'] as String?;
      if (newRt != null && newRt != rt) await repo.setSecret(account.id, 'refresh', newRt); // rotated
      if (_access == null) throw const CloudAuthExpired();
      return _access!;
    } on FlutterAppAuthPlatformException catch (e) {
      throw CloudAuthExpired(e.message);
    }
  }
}

/// Box token exchange goes through the LoloScan API so the Box client secret
/// stays on the server.
Future<Map<String, dynamic>> _backendToken(Map<String, String> body) async {
  final r = await http.post(Uri.parse('${AppConfig.apiBaseUrl}/v1/oauth/box/token'),
      headers: {'Content-Type': 'application/json'}, body: jsonEncode({...body, 'redirect_uri': AppConfig.oauthRedirect}));
  if (r.statusCode == 400 || r.statusCode == 401) throw const CloudAuthExpired('box refresh rejected');
  if (r.statusCode >= 300) throw CloudError(r.statusCode, r.body);
  final j = jsonDecode(r.body) as Map<String, dynamic>;
  final exp = j['expires_in'] as int?;
  return {...j, 'expires_at': exp == null ? null : DateTime.now().add(Duration(seconds: exp))};
}

class _GoogleTokens implements TokenSource {
  static const scopes = ['https://www.googleapis.com/auth/drive.file'];
  String? _token;

  @override
  Future<String> accessToken({bool refresh = false}) async {
    if (refresh && _token != null) {
      await GoogleSignIn.instance.authorizationClient.clearAuthorizationToken(accessToken: _token!);
      _token = null;
    }
    if (_token != null) return _token!;
    final auth = await GoogleSignIn.instance.authorizationClient.authorizationForScopes(scopes);
    if (auth == null) throw const CloudAuthExpired('Google authorization needed');
    return _token = auth.accessToken;
  }
}

class _SupabaseTokens implements TokenSource {
  @override
  Future<String> accessToken({bool refresh = false}) async {
    final auth = sb.Supabase.instance.client.auth;
    if (refresh) await auth.refreshSession();
    final s = auth.currentSession;
    if (s == null) throw const CloudAuthExpired('signed out');
    return s.accessToken;
  }
}

/// Connects, builds stores for, and disconnects cloud accounts.
class CloudConnector {
  CloudConnector(this.repo);
  final CloudAccountsRepository repo;
  static bool _googleReady = false;
  final _stores = <String, CloudStore>{};

  Future<void> _initGoogle() async {
    if (_googleReady) return;
    await GoogleSignIn.instance.initialize(
        serverClientId: AppConfig.googleServerClientId.isEmpty ? null : AppConfig.googleServerClientId);
    _googleReady = true;
  }

  /// Interactive Google sign-in + Drive consent (drive.file scope only).
  Future<CloudAccount> connectGoogleDrive() async {
    await _initGoogle();
    final user = await GoogleSignIn.instance.authenticate();
    await user.authorizationClient.authorizeScopes(_GoogleTokens.scopes);
    final acc = await repo.add(CloudProvider.googleDrive, user.email, {'email': user.email});
    await _verify(acc);
    return acc;
  }

  Future<CloudAccount> connectOAuth(CloudProvider p) async {
    final spec = _spec(p);
    final config = AuthorizationServiceConfiguration(authorizationEndpoint: spec.authorize, tokenEndpoint: spec.token);
    String? refresh;
    if (p == CloudProvider.box) {
      final a = await const FlutterAppAuth().authorize(AuthorizationRequest(spec.clientId, AppConfig.oauthRedirect,
          serviceConfiguration: config, scopes: spec.scopes, additionalParameters: spec.extra));
      final t = await _backendToken(
          {'grant_type': 'authorization_code', 'code': a.authorizationCode!, 'code_verifier': a.codeVerifier!});
      refresh = t['refresh_token'] as String?;
    } else {
      final r = await const FlutterAppAuth().authorizeAndExchangeCode(AuthorizationTokenRequest(
          spec.clientId, AppConfig.oauthRedirect,
          serviceConfiguration: config, scopes: spec.scopes, additionalParameters: spec.extra));
      refresh = r.refreshToken;
    }
    if (refresh == null) throw const CloudAuthExpired('provider returned no refresh token');
    final acc = await repo.add(p, p.label, const {}, secrets: {'refresh': refresh});
    await _verify(acc);
    return acc;
  }

  Future<CloudAccount> connectWebDav({
    required CloudProvider provider,
    required String url,
    required String username,
    required String password,
  }) async {
    final config = {'url': url, 'username': username};
    final probe = _webdav(config, password, provider);
    await probe.ensureFolders(''); // fails fast on wrong URL/credentials
    return repo.add(provider, '$username @ ${Uri.parse(url).host}', config, secrets: {'password': password});
  }

  Future<CloudAccount> connectS3({
    required String endpoint,
    required String region,
    required String bucket,
    required String accessKey,
    required String secretKey,
  }) async {
    final config = {'endpoint': endpoint, 'region': region, 'bucket': bucket, 'accessKey': accessKey};
    await S3Store(endpoint: endpoint, region: region, bucket: bucket, accessKey: accessKey, secretKey: secretKey)
        .list('');
    return repo.add(CloudProvider.s3, '$bucket @ ${Uri.parse(endpoint).host}', config, secrets: {'secretKey': secretKey});
  }

  /// LoloScan Cloud uses the signed-in Supabase account.
  Future<CloudAccount> connectLoloScanCloud() async {
    final user = sb.Supabase.instance.client.auth.currentUser;
    if (user == null) throw const CloudAuthExpired('sign in to LoloScan Cloud first');
    return repo.add(CloudProvider.supabase, user.email ?? 'LoloScan Cloud', {'userId': user.id});
  }

  Future<void> _verify(CloudAccount a) async {
    try {
      final s = await storeFor(a);
      await s.ensureFolders(a.backupFolder);
    } catch (_) {
      await repo.remove(a.id);
      rethrow;
    }
  }

  WebDavStore _webdav(Map<String, dynamic> c, String password, CloudProvider p) => p == CloudProvider.nextcloud &&
          !(c['url'] as String).contains('/remote.php/')
      ? WebDavStore.nextcloud(server: c['url'] as String, username: c['username'] as String, appPassword: password)
      : WebDavStore(baseUrl: c['url'] as String, username: c['username'] as String, password: password, provider: p);

  Future<CloudStore> storeFor(CloudAccount a) async {
    final cached = _stores[a.id];
    if (cached != null) return cached;
    final CloudStore s;
    switch (a.provider) {
      case CloudProvider.googleDrive:
        await _initGoogle();
        s = GoogleDriveStore(_GoogleTokens());
      case CloudProvider.oneDrive:
        s = OneDriveStore(_StoredOAuthTokens(a, repo, a.provider));
      case CloudProvider.dropbox:
        s = DropboxStore(_StoredOAuthTokens(a, repo, a.provider));
      case CloudProvider.box:
        s = BoxStore(_StoredOAuthTokens(a, repo, a.provider));
      case CloudProvider.supabase:
        s = SupabaseStore(
          url: AppConfig.supabaseUrl,
          publishableKey: AppConfig.supabaseAnonKey,
          userId: a.config['userId'] as String,
          tokens: _SupabaseTokens(),
        );
      case CloudProvider.webdav || CloudProvider.nextcloud:
        final pw = await repo.secret(a.id, 'password');
        if (pw == null) throw const CloudAuthExpired('password missing');
        s = _webdav(a.config, pw, a.provider);
      case CloudProvider.s3:
        final sk = await repo.secret(a.id, 'secretKey');
        if (sk == null) throw const CloudAuthExpired('secret key missing');
        s = S3Store(
          endpoint: a.config['endpoint'] as String,
          region: a.config['region'] as String,
          bucket: a.config['bucket'] as String,
          accessKey: a.config['accessKey'] as String,
          secretKey: sk,
        );
    }
    return _stores[a.id] = s;
  }

  /// Re-runs the provider sign-in for an account whose token expired.
  Future<void> reconnect(CloudAccount a) async {
    _stores.remove(a.id);
    switch (a.provider) {
      case CloudProvider.googleDrive:
        await _initGoogle();
        final user = await GoogleSignIn.instance.authenticate();
        await user.authorizationClient.authorizeScopes(_GoogleTokens.scopes);
      case CloudProvider.oneDrive || CloudProvider.dropbox || CloudProvider.box:
        final fresh = await connectOAuth(a.provider);
        final rt = await repo.secret(fresh.id, 'refresh');
        await repo.setSecret(a.id, 'refresh', rt!);
        await repo.remove(fresh.id);
      default:
        break;
    }
  }

  /// Revokes access where the provider offers an endpoint, then forgets the
  /// account locally. Files already stored in the cloud are not deleted.
  Future<void> disconnect(CloudAccount a) async {
    try {
      switch (a.provider) {
        case CloudProvider.googleDrive:
          await _initGoogle();
          await GoogleSignIn.instance.disconnect();
        case CloudProvider.dropbox:
          final s = await storeFor(a) as DropboxStore;
          await s.revoke();
        case CloudProvider.box:
          // Box needs the client secret to revoke, so the backend does it.
          final token = await repo.secret(a.id, 'refresh');
          if (token != null && AppConfig.apiConfigured) {
            await http.post(Uri.parse('${AppConfig.apiBaseUrl}/v1/oauth/box/revoke'),
                headers: {'Content-Type': 'application/json'}, body: jsonEncode({'token': token}));
          }
        default:
          break;
      }
    } catch (_) {
      // Revocation is best effort; local secrets are removed regardless.
    }
    _stores.remove(a.id);
    await repo.remove(a.id);
  }
}

final secretStoreProvider = Provider<SecretStore>((ref) => const KeystoreSecretStore());
final cloudAccountsProvider =
    Provider<CloudAccountsRepository>((ref) => CloudAccountsRepository(ref.watch(libraryDatabaseProvider), ref.watch(secretStoreProvider)));
final cloudConnectorProvider = Provider<CloudConnector>((ref) => CloudConnector(ref.watch(cloudAccountsProvider)));
