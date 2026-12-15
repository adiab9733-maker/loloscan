import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/migration/presentation/shared_intake.dart';
import 'features/security/app_lock_gate.dart';
import 'features/splash/splash_overlay.dart';
import 'features/settings/settings_controller.dart';
import 'l10n/app_localizations.dart';

class LoloScanApp extends ConsumerWidget {
  const LoloScanApp({super.key, this.showSplash = true});

  /// Animated brand splash on cold start (tests may turn it off).
  final bool showSplash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final router = ref.watch(routerProvider);
    final deviceLang = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    final arabic = (s.locale?.languageCode ?? deviceLang) == 'ar';
    return MaterialApp.router(
      onGenerateTitle: (c) => AppLocalizations.of(c).appName,
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      locale: s.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light(s.accent, arabic: arabic),
      darkTheme: AppTheme.dark(s.accent, arabic: arabic, amoled: s.themeMode == AppThemeMode.amoled),
      themeMode: switch (s.themeMode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark || AppThemeMode.amoled => ThemeMode.dark,
      },
      builder: (context, child) => SplashOverlay(
        enabled: showSplash,
        child: AppLockGate(child: SharedIntake(child: child ?? const SizedBox())),
      ),
    );
  }
}
