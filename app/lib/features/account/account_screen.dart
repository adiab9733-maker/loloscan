import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../../l10n/app_localizations.dart';

/// Not com.loloscan.app: that scheme belongs to AppAuth's redirect activity.
const loginCallback = 'loloscan://login-callback';

/// Optional LoloScan Cloud account (Supabase Auth). Scanning and the local
/// library never need it. Shown only when the build has a Supabase project
/// configured; otherwise the screen says so instead of pretending.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});
  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool _busy = false;

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
    } on AuthException catch (e) {
      if (mounted) _snack(e.message);
    } catch (e) {
      if (mounted) _snack('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _emailLink() async {
    final t = AppLocalizations.of(context);
    final email = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.signInWithEmail),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(labelText: t.email),
          ),
          const SizedBox(height: 8),
          Text(t.magicLinkBody, style: Theme.of(c).textTheme.bodySmall),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t.sendLink)),
        ],
      ),
    );
    final addr = email.text.trim();
    if (ok != true || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(addr)) return;
    await _run(() async {
      await Supabase.instance.client.auth.signInWithOtp(email: addr, emailRedirectTo: loginCallback);
      if (mounted) _snack(t.magicLinkSent(addr));
    });
  }

  Future<void> _oauth(OAuthProvider p) => _run(() async {
        await Supabase.instance.client.auth.signInWithOAuth(p, redirectTo: loginCallback);
      });

  Future<void> _deleteAccount(User user) async {
    final t = AppLocalizations.of(context);
    final confirm = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded),
        title: Text(t.deleteAccount),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t.deleteAccountBody),
          const SizedBox(height: 12),
          TextField(controller: confirm, decoration: InputDecoration(labelText: t.typeDeleteToConfirm)),
        ]),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(c, false), child: Text(t.cancel)),
          TextButton(
            onPressed: () => Navigator.pop(c, confirm.text.trim().toUpperCase() == 'DELETE' || confirm.text.trim() == 'حذف'),
            child: Text(t.deleteAccount),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() async {
      final token = Supabase.instance.client.auth.currentSession?.accessToken;
      if (token == null) throw StateError(t.signInExpired);
      final r = await http.delete(
        Uri.parse('${AppConfig.apiBaseUrl}/v1/account'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (r.statusCode != 204) throw StateError(t.deleteAccountFailed(r.statusCode));
      await Supabase.instance.client.auth.signOut();
      if (mounted) _snack(t.accountDeleted);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    if (!AppConfig.cloudConfigured) {
      return Scaffold(
        appBar: AppBar(title: Text(t.loloScanCloud)),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Icon(Icons.cloud_off_outlined, size: 48),
            const SizedBox(height: 12),
            Text(t.cloudNotConfiguredBody, textAlign: TextAlign.center),
          ]),
        ),
      );
    }
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, _) {
        final user = Supabase.instance.client.auth.currentUser;
        return Scaffold(
          appBar: AppBar(title: Text(t.loloScanCloud)),
          body: ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
            if (_busy) const LinearProgressIndicator(),
            ListTile(
              leading: CircleAvatar(child: Icon(user == null ? Icons.person_outline : Icons.person)),
              title: Text(user?.email ?? t.guestMode),
              subtitle: Text(user == null ? t.guestModeBody : t.signedInBody),
            ),
            if (user == null) ...[
              ListTile(leading: const Icon(Icons.email_outlined), title: Text(t.signInWithEmail), onTap: _busy ? null : _emailLink),
              ListTile(
                leading: const Icon(Icons.g_mobiledata, size: 32),
                title: Text(t.signInWithGoogle),
                onTap: _busy ? null : () => _oauth(OAuthProvider.google),
              ),
              ListTile(
                leading: const Icon(Icons.apple),
                title: Text(t.signInWithApple),
                onTap: _busy ? null : () => _oauth(OAuthProvider.apple),
              ),
            ] else ...[
              ListTile(
                leading: const Icon(Icons.devices_other),
                title: Text(t.thisDevice),
                subtitle: Text(t.lastSignIn(user.lastSignInAt ?? '-')),
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(t.signOut),
                subtitle: Text(t.signOutBody),
                onTap: _busy ? null : () => _run(() => Supabase.instance.client.auth.signOut()),
              ),
              ListTile(
                leading: const Icon(Icons.logout_outlined),
                title: Text(t.signOutEverywhere),
                onTap: _busy ? null : () => _run(() => Supabase.instance.client.auth.signOut(scope: SignOutScope.global)),
              ),
              const Divider(),
              ListTile(
                leading: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
                title: Text(t.deleteAccount, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                subtitle: Text(AppConfig.apiConfigured ? t.deleteAccountHint : t.deleteAccountNeedsApi),
                onTap: _busy || !AppConfig.apiConfigured ? null : () => _deleteAccount(user),
              ),
            ],
          ]),
        );
      },
    );
  }
}
