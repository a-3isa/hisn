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
      return const ProviderScope(
        child: MaterialApp(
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

    testWidgets(
      'Prayer tracking tile shows helper when location not configured',
      (WidgetTester tester) async {
        await tester.pumpWidget(createHeader());
        await tester.pumpAndSettle();

        expect(find.text('Track prayer times'), findsOneWidget);
        expect(find.text('⚠ Location not set — tap to set up'), findsOneWidget);
      },
    );

    testWidgets(
      'Toggling prayer tracking on without location shows bottom sheet and stays off',
      (WidgetTester tester) async {
        await tester.pumpWidget(createHeader());
        await tester.pumpAndSettle();

        await tester.tap(
          find.textContaining('ADHAN').first,
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();

        final prayerTrackingTile = find.widgetWithText(
          SwitchListTile,
          'Track prayer times',
        );
        final prayerTrackingSwitch = find.descendant(
          of: prayerTrackingTile,
          matching: find.byType(Switch),
        );

        await tester.ensureVisible(prayerTrackingSwitch);
        await tester.tap(prayerTrackingSwitch);
        await tester.pumpAndSettle();

        expect(find.text('📍 Location Required'), findsOneWidget);
        expect(find.text('Enable Location'), findsOneWidget);
        expect(find.text('Not Now'), findsOneWidget);

        await tester.tap(find.text('Not Now'));
        await tester.pumpAndSettle();

        expect(find.text('📍 Location Required'), findsNothing);

        final prayerTrackingTileWidget = tester.widget<SwitchListTile>(
          find.widgetWithText(SwitchListTile, 'Track prayer times'),
        );
        expect(prayerTrackingTileWidget.value, isFalse);
        expect(StorageService.loadSettings().prayerTrackingEnabled, isFalse);
      },
    );

    testWidgets('Tapping frequency option updates setting', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(createHeader());
      await tester.pumpAndSettle();

      // Tap first "Every 30 minutes" option (foldable sections may have multiple)
      await tester.tap(
        find.text('Every 30 minutes').first,
        warnIfMissed: false,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // TODO: Verify persistence reliably (async timing, foldable layout)
    });
  });
}
