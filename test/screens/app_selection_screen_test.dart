import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/l10n/generated/app_localizations.dart';
import 'package:hisn/screens/app_selection_screen.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const deviceAppsChannel = MethodChannel('g123k/device_apps');

  Widget createTestApp(Widget home) {
    return MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
      locale: const Locale('en'),
      home: home,
    );
  }

  Map<String, Object?> fakeInstalledApp({
    required String packageName,
    required String appName,
    int category = 4,
  }) {
    return <String, Object?>{
      'app_name': appName,
      'apk_file_path': '/data/app/$packageName/base.apk',
      'package_name': packageName,
      'version_name': '1.0.0',
      'version_code': 1,
      'data_dir': '/data/user/0/$packageName',
      'system_app': false,
      'install_time': 1,
      'update_time': 1,
      'is_enabled': true,
      'category': category,
    };
  }

  group('AppSelectionScreen', () {
    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(deviceAppsChannel, null);
      await StorageService.resetForTesting();
    });

    testWidgets('does not throw when disposed before apps finish loading', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
      final capturedErrors = <FlutterErrorDetails>[];
      final originalOnError = FlutterError.onError;
      FlutterError.onError = (FlutterErrorDetails details) {
        capturedErrors.add(details);
      };

      final appsResponseCompleter = Completer<List<Map<String, Object?>>>();

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(deviceAppsChannel, (MethodCall call) async {
            if (call.method == 'getInstalledApps') {
              return appsResponseCompleter.future;
            }
            return null;
          });

      await tester.pumpWidget(createTestApp(const AppSelectionScreen()));
      await tester.pump();

      await tester.pumpWidget(createTestApp(const SizedBox.shrink()));
      await tester.pump();

      appsResponseCompleter.complete(<Map<String, Object?>>[
        fakeInstalledApp(
          packageName: 'com.example.social',
          appName: 'Example Social',
        ),
      ]);

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      FlutterError.onError = originalOnError;

      expect(
        capturedErrors.where(
          (details) => details.exceptionAsString().contains(
            'setState() called after dispose',
          ),
        ),
        isEmpty,
      );
    });
  });
}
