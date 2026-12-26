import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/prayer_service.dart';
import '../services/prayer_service_helper.dart';
import '../services/storage_service.dart';
import '../services/location_service.dart';
import '../models/prayer_record.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';
import '../l10n/generated/app_localizations.dart';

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
  bool _isRefreshing = false;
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

  Future<void> _onRefresh() async {
    if (_isRefreshing) return;
    if (!mounted) return;
    setState(() => _isRefreshing = true);
    try {
      Map<String, double>? loc = await PrayerServiceHelper.getCurrentLocation();
      if (loc == null) {
        try {
          final pos = await LocationService().determinePosition();
          loc = {'latitude': pos.latitude, 'longitude': pos.longitude};
        } catch (_) {
          // LocationService now throws on failure — fall through
        }
      }
      if (loc != null) {
        final settings = StorageService.loadPrayerSettings();
        await StorageService.savePrayerSettings(
          settings.copyWith(
            latitude: loc['latitude']!,
            longitude: loc['longitude']!,
          ),
        );
      }
      await _loadData();
      if (mounted && _prayerTimes == null) {
        _showRefreshFailureSnackBar(context);
      }
    } catch (_) {
      if (mounted) _showRefreshFailureSnackBar(context);
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  void _showRefreshFailureSnackBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.prayerWidgetRefreshFailed),
        behavior: SnackBarBehavior.floating,
      ),
    );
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
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isRefreshing)
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppConstants.textSecondary.withValues(
                          alpha: 0.7,
                        ),
                      ),
                    )
                  else
                    IconButton(
                      icon: Icon(
                        Icons.refresh_rounded,
                        size: 20,
                        color: AppConstants.textSecondary.withValues(
                          alpha: 0.7,
                        ),
                      ),
                      onPressed: _onRefresh,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.access_time_rounded,
                    size: 16,
                    color: AppConstants.textSecondary.withValues(alpha: 0.7),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildPrayerRow('Fajr', _prayerTimes!.fajr, PrayerName.fajr),
          const SizedBox(height: 12),
          _buildPrayerRow('Sunrise', _prayerTimes!.sunrise, null),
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

  /// [prayerName] is null for sunrise, which is shown but is not a prayer.
  Widget _buildPrayerRow(String name, DateTime time, PrayerName? prayerName) {
    // Determine if this is the next prayer or current active one
    // This is a simple check, could be more sophisticated
    final isNext = _getNextPrayer() == prayerName;
    final isCompleted = _prayerStatus[prayerName] ?? false;
    final now = DateTime.now();
    final isPassed = time.isBefore(now);

    final displayName = LocaleHelper.isArabic
        ? (prayerName?.arabicName ?? 'الشروق')
        : (prayerName?.displayName ?? name);
    final timeStr = LocaleHelper.localizeDigits(
      DateFormat.jm(LocaleHelper.languageCode).format(time),
    );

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
            border: prayerName == null
                ? null
                : Border.all(
                    color: isCompleted
                        ? AppConstants.success
                        : (isNext
                              ? AppConstants.secondaryGold
                              : AppConstants.textSecondary.withValues(
                                  alpha: 0.3,
                                )),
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
          if (prayerName == null)
            const SizedBox(width: 16) // Keeps times aligned
          else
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
