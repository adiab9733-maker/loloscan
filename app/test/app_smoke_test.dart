import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqa/app.dart';
import 'package:waraqa/core/providers.dart';
import 'package:waraqa/features/settings/settings_controller.dart';

Future<void> pumpApp(WidgetTester tester, {String? locale}) async {
  SharedPreferences.setMockInitialValues({'locale': ?locale});
  final prefs = await SharedPreferences.getInstance();
  final dir = Directory.systemTemp.createTempSync('waraqa_test');
  final storage = AppStorage(dir);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      appStorageProvider.overrideWithValue(storage),
      sharedPrefsProvider.overrideWithValue(prefs),
    ],
    child: const WaraqaApp(),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('boots in English with five-tab navigation and empty state', (tester) async {
    await pumpApp(tester, locale: 'en');
    expect(find.text('Quick scan'), findsOneWidget);
    expect(find.text('No documents yet'), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();
    expect(find.text('Merge PDF'), findsOneWidget);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('App lock'), findsOneWidget);
  });

  testWidgets('boots in Arabic with right-to-left layout', (tester) async {
    await pumpApp(tester, locale: 'ar');
    expect(find.text('مسح سريع'), findsOneWidget);
    final dir = Directionality.of(tester.element(find.text('مسح سريع')));
    expect(dir, TextDirection.rtl);
  });
}
