import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/models/app_settings.dart';

void main() {
  group('AppSettings', () {
    test('notifies listeners when prayer tracking changes', () {
      final notifier = ValueNotifier(AppSettings.defaults());
      var notifications = 0;
      notifier.addListener(() => notifications++);

      notifier.value = notifier.value.copyWith(prayerTrackingEnabled: true);

      expect(notifications, 1);
      expect(notifier.value.prayerTrackingEnabled, isTrue);
    });
  });
}
