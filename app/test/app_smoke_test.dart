import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:loloscan/app.dart';
import 'package:loloscan/core/providers.dart';
import 'package:loloscan/features/settings/settings_controller.dart';

Future<void> pumpApp(WidgetTester tester, {String? locale}) async {
  SharedPreferences.setMockInitialValues({'locale': ?locale});
  final prefs = await SharedPreferences.getInstance();
  final dir = Directory.systemTemp.createTempSync('loloscan_test');
  final storage = AppStorage(dir);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      appStorageProvider.overrideWithValue(storage),
      sharedPrefsProvider.overrideWithValue(prefs),
    ],
    child: const LoloScanApp(showSplash: false),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('boots in English with five-tab navigation and empty state', (tester) async {
    await pumpApp(tester, locale: 'en');
    expect(find.text('Quick scan'), findsOneWidget);
    expect(find.text('LoloScan', findRichText: true), findsWidgets);
    expect(find.text('No documents yet'), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();
    expect(find.text('Merge PDF'), findsOneWidget);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Migration Center'), findsOneWidget);
    expect(find.text('Backup & Restore'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('App lock'), 300, scrollable: find.byType(Scrollable).last);
    expect(find.text('App lock'), findsOneWidget);
  });

  testWidgets('animated splash shows brand, then gets out of the way', (tester) async {
    SharedPreferences.setMockInitialValues({'locale': 'en'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        appStorageProvider.overrideWithValue(AppStorage(Directory.systemTemp.createTempSync('loloscan_splash'))),
        sharedPrefsProvider.overrideWithValue(prefs),
      ],
      child: const LoloScanApp(),
    ));
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('Scan Smart. Live Paperless.'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Scan Smart. Live Paperless.'), findsNothing);
    expect(find.text('Quick scan'), findsOneWidget);
  });

  testWidgets('boots in Arabic with right-to-left layout', (tester) async {
    await pumpApp(tester, locale: 'ar');
    expect(find.text('مسح سريع'), findsOneWidget);
    expect(find.text('لولو سكان'), findsWidgets);
    final dir = Directionality.of(tester.element(find.text('مسح سريع')));
    expect(dir, TextDirection.rtl);
  });
}
