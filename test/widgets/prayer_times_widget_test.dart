import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/models/prayer_time_settings.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:hisn/widgets/prayer_times_widget.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shows sunrise between Fajr and Dhuhr', (tester) async {
    await tester.runAsync(() async {
      await initializeDateFormatting();
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
      await StorageService.savePrayerSettings(
        const PrayerTimeSettings(
          enabled: true,
          latitude: 21.4225,
          longitude: 39.8262,
          calculationMethod: 'muslim_world_league',
          madhab: 'shafi',
        ),
      );
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: PrayerTimesWidget())),
      );
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    Finder label(String en, String ar) => find.byWidgetPredicate(
      (w) => w is Text && (w.data == en || w.data == ar),
    );
    double y(Finder f) => tester.getTopLeft(f).dy;

    final sunrise = label('Sunrise', 'الشروق');
    expect(sunrise, findsOneWidget);
    expect(y(label('Fajr', 'الفجر')), lessThan(y(sunrise)));
    expect(y(sunrise), lessThan(y(label('Dhuhr', 'الظهر'))));

    await tester.runAsync(StorageService.resetForTesting);
  });
}
