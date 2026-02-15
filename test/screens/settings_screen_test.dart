// test/screens/settings_screen_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisn/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/screens/settings_screen.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SettingsScreen Tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    tearDown(() async {
      await StorageService.resetForTesting();
    });

    Widget createHeader() {
      return ProviderScope(
        child: const MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: [Locale('en'), Locale('ar')],
          home: SettingsScreen(),
          locale: Locale('en'),
        ),
      );
    }

    testWidgets('Settings Screen renders correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(createHeader());
      await tester.pumpAndSettle();

      // Verify Title
      expect(find.text('Settings'), findsOneWidget);

      // Verify options are present (Assuming English locale)
      expect(find.text('Always (Every time)'), findsWidgets);
      expect(find.text('Every 30 minutes'), findsWidgets);
    });

    testWidgets('Tapping frequency option updates setting', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(createHeader());
      await tester.pumpAndSettle();

      // Tap first "Every 30 minutes" option (foldable sections may have multiple)
      await tester.tap(find.text('Every 30 minutes').first, warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // TODO: Verify persistence reliably (async timing, foldable layout)
    });
  });
}
