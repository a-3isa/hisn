// test/services/overlay_navigation_handler_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/services/overlay_navigation_handler.dart';

void main() {
  group('OverlayNavigationHandler', () {
    test('handleNavigation with null navigator does not throw', () async {
      await expectLater(
        OverlayNavigationHandler.handleNavigation(
          <String, dynamic>{'contentType': 'quran', 'surahId': 1},
          navigator: null,
          contextForSnackBar: null,
        ),
        completes,
      );
    });

    test('handleNavigation with unknown content type does not throw', () async {
      await expectLater(
        OverlayNavigationHandler.handleNavigation(
          <String, dynamic>{'contentType': 'unknown'},
          navigator: null,
          contextForSnackBar: null,
        ),
        completes,
      );
    });

    test('handleNavigation with empty args does not throw', () async {
      await expectLater(
        OverlayNavigationHandler.handleNavigation(
          <String, dynamic>{},
          navigator: null,
          contextForSnackBar: null,
        ),
        completes,
      );
    });
  });
}
