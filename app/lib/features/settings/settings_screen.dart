import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../billing/entitlements.dart';
import '../security/app_lock_gate.dart';
import '../splash/brand_mark.dart';
import 'settings_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final s = ref.watch(settingsProvider);
    final c = ref.read(settingsProvider.notifier);
    final ent = Entitlements.forBuild();
    final user = AppConfig.cloudConfigured ? Supabase.instance.client.auth.currentUser : null;

    Future<void> toggleLock(bool on) async {
      final lock = ref.read(appLockServiceProvider).service;
      if (!on) {
        c.setAppLock(false);
        return;
      }
      final pin = await showDialog<String>(context: context, builder: (_) => const _NewPinDialog());
      if (pin == null) return;
      await lock.setPin(pin);
      c.setAppLock(true);
    }

    return Scaffold(
      appBar: AppBar(title: Text(t.settings)),
      body: ListView(children: [
        _Header(t.account),
        ListTile(
          leading: CircleAvatar(child: Icon(user == null ? Icons.person_outline : Icons.person)),
          title: Text(user?.email ?? t.guestMode),
          subtitle: Text('${t.edition}: ${ent.plan.name}'),
          trailing: !AppConfig.cloudConfigured
              ? null
              : user == null
                  ? FilledButton.tonal(onPressed: () => _signIn(context), child: Text(t.signIn))
                  : TextButton(onPressed: () => Supabase.instance.client.auth.signOut(), child: Text(t.signOut)),
        ),
        _Header(t.appearance),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SegmentedButton<AppThemeMode>(
            segments: [
              ButtonSegment(value: AppThemeMode.system, label: Text(t.themeSystem)),
              ButtonSegment(value: AppThemeMode.light, label: Text(t.themeLight)),
              ButtonSegment(value: AppThemeMode.dark, label: Text(t.themeDark)),
              ButtonSegment(value: AppThemeMode.amoled, label: Text(t.themeAmoled)),
            ],
            selected: {s.themeMode},
            onSelectionChanged: (v) => c.setThemeMode(v.first),
          ),
        ),
        ListTile(
          title: Text(t.accentColor),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(spacing: 10, children: [
              for (final a in AppTheme.accents)
                GestureDetector(
                  onTap: () => c.setAccent(a),
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: a,
                    child: s.accent.toARGB32() == a.toARGB32() ? const Icon(Icons.check, size: 18, color: Colors.white) : null,
                  ),
                ),
            ]),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.language),
          title: Text(t.language),
          trailing: DropdownButton<String>(
            value: s.locale?.languageCode ?? 'system',
            underline: const SizedBox(),
            onChanged: (v) => c.setLocale(v == 'system' ? null : Locale(v!)),
            items: [
              DropdownMenuItem(value: 'system', child: Text(t.themeSystem)),
              const DropdownMenuItem(value: 'ar', child: Text('العربية')),
              const DropdownMenuItem(value: 'en', child: Text('English')),
            ],
          ),
        ),
        _Header(t.security),
        SwitchListTile(secondary: const Icon(Icons.fingerprint), title: Text(t.appLock), subtitle: Text(t.appLockBody), value: s.appLock, onChanged: toggleLock),
        SwitchListTile(
          secondary: const Icon(Icons.screenshot_monitor),
          title: Text(t.screenshotProtection),
          value: s.screenshotProtection,
          onChanged: c.setScreenshotProtection,
        ),
        _Header(t.privacy),
        SwitchListTile(secondary: const Icon(Icons.auto_awesome), title: Text(t.aiConsent), subtitle: Text(t.aiConsentBody), value: s.aiConsent, onChanged: c.setAiConsent),
        SwitchListTile(
          secondary: const Icon(Icons.cloud_outlined),
          title: Text(t.cloudBackup),
          value: s.cloudBackup,
          onChanged: user == null ? null : c.setCloudBackup,
        ),
        SwitchListTile(secondary: const Icon(Icons.wifi), title: Text(t.wifiOnly), value: s.wifiOnly, onChanged: c.setWifiOnly),
        _Header(t.about),
        AboutListTile(
          icon: const Icon(Icons.info_outline),
          applicationName: t.appName,
          applicationVersion: '1.1.0',
          applicationIcon: SizedBox.square(dimension: 56, child: CustomPaint(painter: BrandMarkPainter())),
          applicationLegalese: t.tagline,
          aboutBoxChildren: [
            const SizedBox(height: 12),
            Text(t.aboutBody),
            const SizedBox(height: 12),
            const Text('Fonts: Manrope, Cairo, Noto Sans Arabic (SIL OFL). OCR: Tesseract (Apache-2.0). '
                'PDF: PDFium (BSD), dart_pdf (Apache-2.0).'),
          ],
        ),
      ]),
    );
  }

  Future<void> _signIn(BuildContext context) async {
    final email = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(ctx).signIn),
        content: TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send link'))],
      ),
    );
    if (ok == true && email.text.contains('@')) {
      // Passwordless magic link; Google/Apple use signInWithOAuth / native.
      await Supabase.instance.client.auth.signInWithOtp(email: email.text.trim(), emailRedirectTo: 'com.loloscan.app://login-callback');
    }
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 24, 16, 4),
        child: Text(text, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}

class _NewPinDialog extends StatefulWidget {
  const _NewPinDialog();
  @override
  State<_NewPinDialog> createState() => _NewPinDialogState();
}

class _NewPinDialogState extends State<_NewPinDialog> {
  final _a = TextEditingController(), _b = TextEditingController();
  String? _err;
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.appLock),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: _a, obscureText: true, maxLength: 6, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t.enterPin)),
        TextField(controller: _b, obscureText: true, maxLength: 6, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t.confirmPassword, errorText: _err)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
        FilledButton(
          onPressed: () {
            if (_a.text.length != 6 || _a.text != _b.text) {
              setState(() => _err = t.passwordsDontMatch);
              return;
            }
            Navigator.pop(context, _a.text);
          },
          child: Text(t.save),
        ),
      ],
    );
  }
}
