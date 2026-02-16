import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/prayer_service.dart';
import '../models/prayer_record.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart'; // Assuming this exists or similar

class PrayerTimesWidget extends StatefulWidget {
  final Object? forceRefresh; // Trigger to reload data

  const PrayerTimesWidget({super.key, this.forceRefresh});

  @override
  State<PrayerTimesWidget> createState() => _PrayerTimesWidgetState();
}

class _PrayerTimesWidgetState extends State<PrayerTimesWidget>
    with WidgetsBindingObserver {
  PrayerTimes? _prayerTimes;
  Map<PrayerName, bool> _prayerStatus = {};
  bool _isLoading = true;
  String? _lastSyncedPrayerTimesSignature;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadData();
  }

  @override
  void didUpdateWidget(PrayerTimesWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.forceRefresh != oldWidget.forceRefresh) {
      _loadData();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadData();
    }
  }

  Future<void> _loadData() async {
    final prayerService = PrayerService();
    final times = await prayerService.getTodayPrayerTimes();
    final status = await prayerService.getTodayPrayerStatus();

    // Sync to native for overlay
    if (times != null) {
      await prayerService.syncPrayerTimesToNative();
      final signature = [
        times.fajr.millisecondsSinceEpoch,
        times.dhuhr.millisecondsSinceEpoch,
        times.asr.millisecondsSinceEpoch,
        times.maghrib.millisecondsSinceEpoch,
        times.isha.millisecondsSinceEpoch,
      ].join('_');

      // Re-apply alarms only when prayer times actually changed.
      // This keeps native alarms aligned with the times shown in UI.
      if (_lastSyncedPrayerTimesSignature != signature) {
        await prayerService.startPrayerScheduler();
        _lastSyncedPrayerTimesSignature = signature;
      }
    }

    if (mounted) {
      setState(() {
        _prayerTimes = times;
        _prayerStatus = status;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox.shrink(); // Or a loading skeleton
    }

    // Dependency on Localizations to force rebuild on language change
    Localizations.localeOf(context);

    if (_prayerTimes == null) {
      return const SizedBox.shrink(); // Hide if no data (e.g. disabled)
    }

    return Container(
      // margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppConstants.backgroundMid.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: AppConstants.textSecondary.withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                LocaleHelper.isArabic ? 'أوقات الصلاة' : 'PRAYER TIMES',
                style: TextStyle(
                  fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppConstants.textSecondary,
                  letterSpacing: LocaleHelper.isArabic ? 0 : 1.2,
                ),
              ),
              Icon(
                Icons.access_time_rounded,
                size: 16,
                color: AppConstants.textSecondary.withValues(alpha: 0.7),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildPrayerRow('Fajr', _prayerTimes!.fajr, PrayerName.fajr),
          const SizedBox(height: 12),
          _buildPrayerRow('Dhuhr', _prayerTimes!.dhuhr, PrayerName.dhuhr),
          const SizedBox(height: 12),
          _buildPrayerRow('Asr', _prayerTimes!.asr, PrayerName.asr),
          const SizedBox(height: 12),
          _buildPrayerRow('Maghrib', _prayerTimes!.maghrib, PrayerName.maghrib),
          const SizedBox(height: 12),
          _buildPrayerRow('Isha', _prayerTimes!.isha, PrayerName.isha),
        ],
      ),
    );
  }

  Widget _buildPrayerRow(String name, DateTime time, PrayerName prayerName) {
    // Determine if this is the next prayer or current active one
    // This is a simple check, could be more sophisticated
    final isNext = _getNextPrayer() == prayerName;
    final isCompleted = _prayerStatus[prayerName] ?? false;
    final now = DateTime.now();
    final isPassed = time.isBefore(now);

    final displayName = LocaleHelper.isArabic
        ? prayerName.arabicName
        : prayerName.displayName;
    final timeStr = DateFormat.jm(LocaleHelper.languageCode).format(time);

    return Row(
      children: [
        // Indicator dot
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isCompleted
                ? AppConstants.success
                : (isNext ? AppConstants.secondaryGold : Colors.transparent),
            border: Border.all(
              color: isCompleted
                  ? AppConstants.success
                  : (isNext
                        ? AppConstants.secondaryGold
                        : AppConstants.textSecondary.withValues(alpha: 0.3)),
              width: 1.5,
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Prayer Name
        Expanded(
          child: Text(
            displayName,
            style: TextStyle(
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
              fontSize: 14,
              fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
              color: isNext
                  ? AppConstants.textPrimary
                  : AppConstants.textSecondary,
            ),
          ),
        ),

        // Prayer Time
        Text(
          timeStr,
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            fontSize: 14,
            fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
            color: isNext
                ? AppConstants.secondaryGold
                : AppConstants.textPrimary,
          ),
        ),

        // Status Icon (if passed)
        if (isPassed || isCompleted) ...[
          const SizedBox(width: 8),
          Icon(
            isCompleted ? Icons.check_circle_rounded : Icons.circle_outlined,
            size: 16,
            color: isCompleted
                ? AppConstants.success
                : AppConstants.textSecondary.withValues(alpha: 0.3),
          ),
        ],
      ],
    );
  }

  PrayerName? _getNextPrayer() {
    if (_prayerTimes == null) return null;
    final now = DateTime.now();
    final times = _prayerTimes!;

    if (now.isBefore(times.fajr)) return PrayerName.fajr;
    if (now.isBefore(times.dhuhr)) return PrayerName.dhuhr;
    if (now.isBefore(times.asr)) return PrayerName.asr;
    if (now.isBefore(times.maghrib)) return PrayerName.maghrib;
    if (now.isBefore(times.isha)) return PrayerName.isha;

    return PrayerName.fajr; // Next day Fajr
  }
}
