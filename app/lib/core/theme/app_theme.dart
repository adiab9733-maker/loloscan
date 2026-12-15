import 'package:material_ui/material_ui.dart';

import 'brand.dart';

enum AppThemeMode { system, light, dark, amoled }

/// LoloScan theme: dark teal, emerald and mint on a cool paper background.
abstract final class AppTheme {
  static const defaultAccent = Brand.emerald;

  /// The brand emerald first; others are user-selectable accents.
  static const accents = <Color>[
    Brand.emerald,
    Color(0xFF2563EB),
    Color(0xFF7C3AED),
    Color(0xFFDB2777),
    Color(0xFFEA580C),
    Color(0xFF15803D),
  ];

  static bool _isBrand(Color c) => c.toARGB32() == Brand.emerald.toARGB32();

  static ThemeData light(Color accent, {required bool arabic}) {
    var scheme = ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.light);
    if (_isBrand(accent)) {
      scheme = scheme.copyWith(
        primary: Brand.emerald,
        onPrimary: Brand.white,
        primaryContainer: const Color(0xFFCFF7EC),
        onPrimaryContainer: Brand.darkTeal,
        secondary: Brand.darkTeal,
        onSecondary: Brand.white,
        tertiary: const Color(0xFF0B7A70),
        surface: Brand.lightBackground,
        onSurface: Brand.darkTeal,
        surfaceContainerLowest: Brand.white,
        surfaceContainerLow: const Color(0xFFEDF4F2),
        surfaceContainer: const Color(0xFFE6EFEC),
        surfaceContainerHigh: const Color(0xFFDFEAE7),
        surfaceContainerHighest: const Color(0xFFD7E4E0),
      );
    }
    return _build(scheme, arabic: arabic);
  }

  static ThemeData dark(Color accent, {required bool arabic, bool amoled = false}) {
    var scheme = ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark);
    if (_isBrand(accent)) {
      scheme = scheme.copyWith(
        primary: Brand.mint,
        onPrimary: Brand.darkTeal,
        primaryContainer: Brand.emerald,
        onPrimaryContainer: Brand.white,
        secondary: Brand.emerald,
        onSecondary: Brand.white,
        tertiary: Brand.mint,
        surface: Brand.darkBackground,
        onSurface: const Color(0xFFE3F1EE),
        surfaceContainerLowest: const Color(0xFF07100F),
        surfaceContainerLow: const Color(0xFF10201E),
        surfaceContainer: const Color(0xFF142825),
        surfaceContainerHigh: Brand.darkTeal,
        surfaceContainerHighest: const Color(0xFF1A3936),
      );
    }
    if (amoled) {
      scheme = scheme.copyWith(
        surface: Colors.black,
        surfaceContainerLowest: Colors.black,
        surfaceContainerLow: const Color(0xFF0A0A0A),
        surfaceContainer: const Color(0xFF111111),
        surfaceContainerHigh: const Color(0xFF161616),
        surfaceContainerHighest: const Color(0xFF1C1C1C),
      );
    }
    return _build(scheme, arabic: arabic);
  }

  static ThemeData _build(ColorScheme scheme, {required bool arabic}) {
    // Arabic UI leads with Cairo; Latin UI leads with Manrope. Each falls back
    // to the other so mixed Arabic/English text renders in brand fonts.
    final family = arabic ? Brand.fontArabic : Brand.fontLatin;
    final fallback = [arabic ? Brand.fontLatin : Brand.fontArabic];
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: family, fontFamilyFallback: fallback);
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: base.textTheme.apply(fontFamily: family, fontFamilyFallback: fallback),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: EdgeInsets.zero,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      }),
    );
  }
}
