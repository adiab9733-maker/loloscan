import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_theme.dart';

class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.system,
    this.accent = AppTheme.defaultAccent,
    this.locale,
    this.appLock = false,
    this.autoLockSeconds = 60,
    this.screenshotProtection = false,
    this.aiConsent = false,
    this.cloudBackup = false,
    this.wifiOnly = true,
    this.autoCapture = true,
    this.defaultFilter = 'autoEnhance',
    this.gridView = true,
  });

  final AppThemeMode themeMode;
  final Color accent;

  /// null follows the device language.
  final Locale? locale;
  final bool appLock;
  final int autoLockSeconds;
  final bool screenshotProtection;

  /// Master switch for sending documents to external AI. Off by default; when
  /// on, each upload still asks for confirmation.
  final bool aiConsent;
  final bool cloudBackup;
  final bool wifiOnly;
  final bool autoCapture;
  final String defaultFilter;
  final bool gridView;

  AppSettings copyWith({
    AppThemeMode? themeMode,
    Color? accent,
    Locale? Function()? locale,
    bool? appLock,
    int? autoLockSeconds,
    bool? screenshotProtection,
    bool? aiConsent,
    bool? cloudBackup,
    bool? wifiOnly,
    bool? autoCapture,
    String? defaultFilter,
    bool? gridView,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        accent: accent ?? this.accent,
        locale: locale != null ? locale() : this.locale,
        appLock: appLock ?? this.appLock,
        autoLockSeconds: autoLockSeconds ?? this.autoLockSeconds,
        screenshotProtection: screenshotProtection ?? this.screenshotProtection,
        aiConsent: aiConsent ?? this.aiConsent,
        cloudBackup: cloudBackup ?? this.cloudBackup,
        wifiOnly: wifiOnly ?? this.wifiOnly,
        autoCapture: autoCapture ?? this.autoCapture,
        defaultFilter: defaultFilter ?? this.defaultFilter,
        gridView: gridView ?? this.gridView,
      );
}

final sharedPrefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('overridden in main'));

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

class SettingsController extends Notifier<AppSettings> {
  SharedPreferences get _p => ref.read(sharedPrefsProvider);

  @override
  AppSettings build() {
    final p = ref.watch(sharedPrefsProvider);
    final lang = p.getString('locale');
    return AppSettings(
      themeMode: AppThemeMode.values.asNameMap()[p.getString('themeMode')] ?? AppThemeMode.system,
      accent: Color(p.getInt('accent') ?? AppTheme.defaultAccent.toARGB32()),
      locale: lang == null ? null : Locale(lang),
      appLock: p.getBool('appLock') ?? false,
      autoLockSeconds: p.getInt('autoLockSeconds') ?? 60,
      screenshotProtection: p.getBool('screenshotProtection') ?? false,
      aiConsent: p.getBool('aiConsent') ?? false,
      cloudBackup: p.getBool('cloudBackup') ?? false,
      wifiOnly: p.getBool('wifiOnly') ?? true,
      autoCapture: p.getBool('autoCapture') ?? true,
      defaultFilter: p.getString('defaultFilter') ?? 'autoEnhance',
      gridView: p.getBool('gridView') ?? true,
    );
  }

  void setThemeMode(AppThemeMode m) {
    _p.setString('themeMode', m.name);
    state = state.copyWith(themeMode: m);
  }

  void setAccent(Color c) {
    _p.setInt('accent', c.toARGB32());
    state = state.copyWith(accent: c);
  }

  void setLocale(Locale? l) {
    l == null ? _p.remove('locale') : _p.setString('locale', l.languageCode);
    state = state.copyWith(locale: () => l);
  }

  void setAppLock(bool v) {
    _p.setBool('appLock', v);
    state = state.copyWith(appLock: v);
  }

  void setScreenshotProtection(bool v) {
    _p.setBool('screenshotProtection', v);
    state = state.copyWith(screenshotProtection: v);
  }

  void setAiConsent(bool v) {
    _p.setBool('aiConsent', v);
    state = state.copyWith(aiConsent: v);
  }

  void setCloudBackup(bool v) {
    _p.setBool('cloudBackup', v);
    state = state.copyWith(cloudBackup: v);
  }

  void setWifiOnly(bool v) {
    _p.setBool('wifiOnly', v);
    state = state.copyWith(wifiOnly: v);
  }

  void setAutoCapture(bool v) {
    _p.setBool('autoCapture', v);
    state = state.copyWith(autoCapture: v);
  }

  void setGridView(bool v) {
    _p.setBool('gridView', v);
    state = state.copyWith(gridView: v);
  }
}
