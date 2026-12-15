import 'package:material_ui/material_ui.dart';

enum AppThemeMode { system, light, dark, amoled }

/// Original Waraqa palette: deep teal ink on warm paper.
abstract final class AppTheme {
  static const defaultAccent = Color(0xFF0F766E);

  static const accents = <Color>[
    Color(0xFF0F766E), // teal (brand)
    Color(0xFF2563EB), // blue
    Color(0xFF7C3AED), // violet
    Color(0xFFDB2777), // pink
    Color(0xFFEA580C), // orange
    Color(0xFF15803D), // green
  ];

  static ThemeData light(Color accent, {required bool arabic}) => _build(
        ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.light),
        arabic: arabic,
      );

  static ThemeData dark(Color accent, {required bool arabic, bool amoled = false}) {
    var scheme = ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark);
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
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    return base.copyWith(
      textTheme: base.textTheme.apply(fontFamily: arabic ? 'NotoSansArabic' : null),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: scheme.surface,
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
        indicatorColor: scheme.secondaryContainer,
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
