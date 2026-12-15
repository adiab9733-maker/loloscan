import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../l10n/app_localizations.dart';
import '../settings/settings_controller.dart';
import 'app_lock.dart';

final appLockServiceProvider = Provider<AppLockFacade>((ref) => AppLockFacade(AppLockService()));

/// UI-facing helper: biometrics first, PIN dialog as fallback.
class AppLockFacade {
  AppLockFacade(this.service);
  final AppLockService service;

  Future<bool> authenticate({required String reason}) async {
    if (await service.biometricsAvailable() && await service.authenticateBiometric(reason)) return true;
    if (!await service.hasPin()) return false;
    final ctx = rootNavigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return false;
    final pin = await showDialog<String>(context: ctx, builder: (_) => const _PinDialog());
    return pin != null && await service.verifyPin(pin);
  }
}

/// Native window flags (Android FLAG_SECURE). iOS hides content in the app
/// switcher through the lock overlay instead.
const _secureChannel = MethodChannel('com.loloscan.app/secure');

Future<void> setScreenshotProtection(bool on) async {
  try {
    await _secureChannel.invokeMethod<void>('setSecure', on);
  } on MissingPluginException {
    // Not available on this platform.
  }
}

/// Covers the whole app with a lock screen when app lock is on: at cold
/// start, and after the app spent [AppSettings.autoLockSeconds] in background.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> with WidgetsBindingObserver {
  late bool _locked = ref.read(settingsProvider).appLock;
  DateTime? _pausedAt;
  bool _obscure = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    setScreenshotProtection(ref.read(settingsProvider).screenshotProtection);
    if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _unlockBiometric());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final s = ref.read(settingsProvider);
    if (!s.appLock) return;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _pausedAt ??= DateTime.now();
      setState(() => _obscure = true); // hide content in the app switcher
    } else if (state == AppLifecycleState.resumed) {
      final away = _pausedAt == null ? Duration.zero : DateTime.now().difference(_pausedAt!);
      _pausedAt = null;
      setState(() {
        _obscure = false;
        if (away.inSeconds >= s.autoLockSeconds) _locked = true;
      });
      if (_locked) _unlockBiometric();
    }
  }

  Future<void> _unlockBiometric() async {
    final svc = ref.read(appLockServiceProvider).service;
    final reason = AppLocalizations.of(context).unlock;
    if (await svc.biometricsAvailable() && await svc.authenticateBiometric(reason)) {
      if (mounted) setState(() => _locked = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(settingsProvider.select((s) => s.screenshotProtection), (_, on) => setScreenshotProtection(on));
    final showLock = ref.watch(settingsProvider).appLock && (_locked || _obscure);
    return Stack(children: [
      widget.child,
      if (showLock) Positioned.fill(child: _LockScreen(onUnlocked: () => setState(() => _locked = false), onBiometric: _unlockBiometric)),
    ]);
  }
}

class _LockScreen extends ConsumerStatefulWidget {
  const _LockScreen({required this.onUnlocked, required this.onBiometric});
  final VoidCallback onUnlocked;
  final VoidCallback onBiometric;

  @override
  ConsumerState<_LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<_LockScreen> {
  String _pin = '';
  String? _error;

  Future<void> _submit() async {
    final ok = await ref.read(appLockServiceProvider).service.verifyPin(_pin);
    if (!mounted) return;
    if (ok) {
      widget.onUnlocked();
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _pin = '';
        _error = AppLocalizations.of(context).wrongPin;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    Widget key(String label, {VoidCallback? onTap, IconData? icon}) => SizedBox(
          width: 76,
          height: 76,
          child: TextButton(
            style: TextButton.styleFrom(shape: const CircleBorder()),
            onPressed: onTap ??
                () {
                  HapticFeedback.selectionClick();
                  setState(() => _pin += label);
                  if (_pin.length >= 6) _submit();
                },
            child: icon != null ? Icon(icon, size: 28) : Text(label, style: const TextStyle(fontSize: 28)),
          ),
        );
    return Material(
      color: scheme.surface,
      child: SafeArea(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.lock_outline, size: 48, color: scheme.primary),
          const SizedBox(height: 16),
          Text(t.enterPin, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < 6; i++)
              Container(
                margin: const EdgeInsets.all(6),
                width: 14,
                height: 14,
                decoration: BoxDecoration(shape: BoxShape.circle, color: i < _pin.length ? scheme.primary : scheme.outlineVariant),
              ),
          ]),
          SizedBox(height: 24, child: _error == null ? null : Text(_error!, style: TextStyle(color: scheme.error))),
          for (final row in const [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']])
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final k in row) key(k)]),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            key('', icon: Icons.fingerprint, onTap: widget.onBiometric),
            key('0'),
            key('', icon: Icons.backspace_outlined, onTap: () => setState(() => _pin = _pin.isEmpty ? '' : _pin.substring(0, _pin.length - 1))),
          ]),
        ]),
      ),
    );
  }
}

class _PinDialog extends StatefulWidget {
  const _PinDialog();
  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _c = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.enterPin),
      content: TextField(controller: _c, autofocus: true, obscureText: true, keyboardType: TextInputType.number, maxLength: 6),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
        FilledButton(onPressed: () => Navigator.pop(context, _c.text), child: Text(t.unlock)),
      ],
    );
  }
}
