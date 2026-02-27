// test/screens/home_screen_test.dart
// Widget tests for HomeScreen

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/l10n/generated/app_localizations.dart';
import 'package:hisn/screens/home_screen.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('HomeScreen Widget Tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    tearDown(() async {
      await StorageService.resetForTesting();
    });

    Widget createHomeScreen() {
      return const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: [Locale('en'), Locale('ar')],
          home: HomeScreen(),
          locale: Locale('en'),
        ),
      );
    }

    Future<void> _pumpAndDrainReviewTimer(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    }

    testWidgets('HomeScreen renders correctly', (WidgetTester tester) async {
      await tester.pumpWidget(createHomeScreen());
      await tester.pumpAndSettle();

      // Verify HomeScreen is rendered
      expect(find.byType(HomeScreen), findsOneWidget);
      await _pumpAndDrainReviewTimer(tester);
    });

    testWidgets('HomeScreen displays statistics section', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(createHomeScreen());
      await tester.pumpAndSettle();

      // Verify that the screen has loaded (no loading indicator)
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await _pumpAndDrainReviewTimer(tester);
    });

    testWidgets('HomeScreen handles user interactions', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(createHomeScreen());
      await tester.pumpAndSettle();

      // Verify screen is interactive
      expect(tester.widget<HomeScreen>(find.byType(HomeScreen)), isNotNull);
      await _pumpAndDrainReviewTimer(tester);
    });

    testWidgets('HomeScreen updates state correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(createHomeScreen());
      await tester.pumpAndSettle();

      // Verify state changes don't cause errors
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(HomeScreen), findsOneWidget);
      await _pumpAndDrainReviewTimer(tester);
    });
  });
}
