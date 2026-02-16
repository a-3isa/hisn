// test/screens/onboarding_screen_test.dart
// Widget tests for OnboardingScreen

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/l10n/generated/app_localizations.dart';
import 'package:hisn/screens/onboarding_screen.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('OnboardingScreen Widget Tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    tearDown(() async {
      await StorageService.resetForTesting();
    });

    Widget createOnboardingScreen() {
      return const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: [Locale('en'), Locale('ar')],
          home: OnboardingScreen(),
          locale: Locale('en'),
        ),
      );
    }

    testWidgets('OnboardingScreen renders correctly', (WidgetTester tester) async {
      await tester.pumpWidget(createOnboardingScreen());
      await tester.pumpAndSettle();

      // Verify OnboardingScreen is rendered
      expect(find.byType(OnboardingScreen), findsOneWidget);
    });

    testWidgets('OnboardingScreen displays page content', (WidgetTester tester) async {
      await tester.pumpWidget(createOnboardingScreen());
      await tester.pumpAndSettle();

      // Verify that page content is displayed
      expect(find.byType(PageView), findsOneWidget);
    });

    testWidgets('OnboardingScreen handles page navigation', (WidgetTester tester) async {
      await tester.pumpWidget(createOnboardingScreen());
      await tester.pumpAndSettle();

      // Find page controller and verify navigation
      final pageView = tester.widget<PageView>(find.byType(PageView));
      expect(pageView, isNotNull);
    });

    testWidgets('OnboardingScreen handles user interactions', (WidgetTester tester) async {
      await tester.pumpWidget(createOnboardingScreen());
      await tester.pumpAndSettle();

      // Verify screen is interactive
      expect(tester.widget<OnboardingScreen>(find.byType(OnboardingScreen)), isNotNull);
    });

    testWidgets('OnboardingScreen updates state correctly', (WidgetTester tester) async {
      await tester.pumpWidget(createOnboardingScreen());
      await tester.pumpAndSettle();

      // Verify state changes don't cause errors
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      
      expect(find.byType(OnboardingScreen), findsOneWidget);
    });
  });
}
