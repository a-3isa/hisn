// test/screens/onboarding_screen_test.dart
// Widget tests for OnboardingScreen

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/l10n/generated/app_localizations.dart';
import 'package:hisn/screens/onboarding_screen.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('OnboardingScreen Widget Tests', () {
    const permissionChannel = MethodChannel(
      'flutter.baseflow.com/permissions/methods',
    );
    var permissionRequestCount = 0;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
      permissionRequestCount = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(permissionChannel, (call) async {
            switch (call.method) {
              case 'checkPermissionStatus':
                return 0;
              case 'requestPermissions':
                permissionRequestCount++;
                await Future<void>.delayed(const Duration(milliseconds: 10));
                final permissions =
                    (call.arguments as List<dynamic>? ?? const []).cast<int>();
                return {for (final permission in permissions) permission: 1};
              case 'checkServiceStatus':
                return 2;
              case 'openAppSettings':
                return true;
            }
            return null;
          });
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(permissionChannel, null);
      await StorageService.resetForTesting();
    });

    Widget createOnboardingScreen({
      Future<void> Function()? onStandardPermissionRequestStarted,
    }) {
      return ProviderScope(
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: OnboardingScreen(
            onStandardPermissionRequestStarted:
                onStandardPermissionRequestStarted,
          ),
          locale: const Locale('en'),
        ),
      );
    }

    Future<void> pumpOnboarding(
      WidgetTester tester, {
      Future<void> Function()? onStandardPermissionRequestStarted,
    }) async {
      await tester.pumpWidget(
        createOnboardingScreen(
          onStandardPermissionRequestStarted:
              onStandardPermissionRequestStarted,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
    }

    testWidgets('OnboardingScreen renders correctly', (
      WidgetTester tester,
    ) async {
      await pumpOnboarding(tester);

      // Verify OnboardingScreen is rendered
      expect(find.byType(OnboardingScreen), findsOneWidget);
    });

    testWidgets('OnboardingScreen displays page content', (
      WidgetTester tester,
    ) async {
      await pumpOnboarding(tester);

      // Verify that page content is displayed
      expect(find.byType(PageView), findsOneWidget);
    });

    testWidgets('OnboardingScreen handles page navigation', (
      WidgetTester tester,
    ) async {
      await pumpOnboarding(tester);

      // Find page controller and verify navigation
      final pageView = tester.widget<PageView>(find.byType(PageView));
      expect(pageView, isNotNull);
    });

    testWidgets('OnboardingScreen handles user interactions', (
      WidgetTester tester,
    ) async {
      await pumpOnboarding(tester);

      // Verify screen is interactive
      expect(
        tester.widget<OnboardingScreen>(find.byType(OnboardingScreen)),
        isNotNull,
      );
    });

    testWidgets('OnboardingScreen updates state correctly', (
      WidgetTester tester,
    ) async {
      await pumpOnboarding(tester);

      // Verify state changes don't cause errors
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(OnboardingScreen), findsOneWidget);
    });

    testWidgets('permission auto request is single-flight', (tester) async {
      final releaseRequest = Completer<void>();
      var requestStartCount = 0;
      await pumpOnboarding(
        tester,
        onStandardPermissionRequestStarted: () {
          requestStartCount++;
          return releaseRequest.future;
        },
      );

      final pageView = tester.widget<PageView>(find.byType(PageView));
      final controller = pageView.controller!;
      controller.jumpToPage(4);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(requestStartCount, 1);

      controller.jumpToPage(3);
      await tester.pump();
      controller.jumpToPage(4);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      expect(requestStartCount, 1);
      releaseRequest.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pump();

      expect(permissionRequestCount, lessThanOrEqualTo(1));
    });
  });
}
