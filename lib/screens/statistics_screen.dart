// lib/screens/statistics_screen.dart
// Detailed statistics and progress tracking screen

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/user_statistics.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';

/// StatisticsScreen shows detailed user progress and statistics.
class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen>
    with WidgetsBindingObserver {
  static const MethodChannel _statsChannel = MethodChannel(
    'com.ahmed.app/stats',
  );

  UserStatistics _stats = UserStatistics.initial();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setupStatsListener();
    _loadStats(forceReload: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _statsChannel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadStats(forceReload: true);
    }
  }

  void _setupStatsListener() {
    _statsChannel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onStatsUpdated') {
        await _loadStats(forceReload: true);
      }
      return null;
    });
  }

  Future<void> _loadStats({required bool forceReload}) async {
    final stats = await StorageService.loadStatisticsAsync(
      forceReload: forceReload,
    );
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.appBarTheme.backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          LocaleHelper.isArabic ? 'تقدمك' : 'Your Progress',
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: AppConstants.primaryGreen,
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  _buildOverviewCard(),
                  const SizedBox(height: 20),
                  _buildReadingStatsCard(),
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _buildOverviewCard() {
    final totalAyahsRead = _stats.totalQuranAyahReads;
    final completionRate =
        (totalAyahsRead / UserStatistics.totalQuranAyahsInMushaf) * 100;
    final progressValue = (completionRate / 100).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppConstants.primaryGreen.withValues(alpha: 0.2),
            AppConstants.backgroundMid.withValues(alpha: 0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppConstants.primaryGreen.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 160,
            height: 160,
            child: Stack(
              children: [
                SizedBox(
                  width: 160,
                  height: 160,
                  child: CircularProgressIndicator(
                    value: progressValue,
                    strokeWidth: 12,
                    backgroundColor: AppConstants.overlayLight,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _getProgressColor(completionRate),
                    ),
                  ),
                ),
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${completionRate.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).textTheme.bodyLarge?.color,
                        ),
                      ),
                      Text(
                        LocaleHelper.isArabic
                            ? 'تقدم القرآن'
                            : 'Quran Progress',
                        style: TextStyle(
                          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                          fontSize: 12,
                          color: Theme.of(context).textTheme.bodySmall?.color,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '$totalAyahsRead/${UserStatistics.totalQuranAyahsInMushaf} '
            '${LocaleHelper.isArabic ? 'آية' : 'Ayahs'}',
            style: TextStyle(
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
              fontSize: 13,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: AppConstants.primaryGreen.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _buildAyahEncouragementMessage(totalAyahsRead),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                fontSize: 14,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getProgressColor(double completionRate) {
    if (completionRate >= 60) return AppConstants.success;
    if (completionRate >= 30) return AppConstants.secondaryGold;
    return AppConstants.primaryGreen;
  }

  Widget _buildReadingStatsCard() {
    final totalAyahReads = _stats.totalQuranAyahReads;
    final uniqueAyahs = _stats.quranAyahsRead;
    final repeatedAyahs = _stats.repeatedQuranAyahReads;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppConstants.overlayLight,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('📊', style: TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Text(
                LocaleHelper.isArabic ? 'إحصاءات القراءة' : 'Reading Stats',
                style: TextStyle(
                  fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _buildStatItem(
                LocaleHelper.isArabic ? 'إجمالي الآيات' : 'Total Ayahs',
                '$totalAyahReads',
                Icons.menu_book_outlined,
                AppConstants.primaryGreen,
              ),
              _buildStatItem(
                LocaleHelper.isArabic ? 'فريدة' : 'Unique',
                '$uniqueAyahs',
                Icons.auto_stories_outlined,
                AppConstants.success,
              ),
              _buildStatItem(
                LocaleHelper.isArabic ? 'مكررة' : 'Repeated',
                '$repeatedAyahs',
                Icons.repeat,
                AppConstants.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: AppConstants.overlayMedium),
          const SizedBox(height: 16),
          Text(
            LocaleHelper.isArabic ? 'توزيع المحتوى' : 'Content Breakdown',
            style: TextStyle(
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
          const SizedBox(height: 12),
          _buildContentBreakdown(),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).textTheme.bodyLarge?.color,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContentBreakdown() {
    final quranCount = _stats.totalQuranAyahReads;
    final supplicationCount = _stats.contentViewed.entries
        .where((e) => _isHisnKey(e.key))
        .fold<int>(0, (sum, e) => sum + e.value);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _buildContentType(
          LocaleHelper.isArabic ? '📖 آيات (إجمالي)' : '📖 Ayahs (Total)',
          quranCount,
        ),
        _buildContentType(
          LocaleHelper.isArabic ? '🤲 دعاء' : '🤲 Dua',
          supplicationCount,
        ),
      ],
    );
  }

  String _buildAyahEncouragementMessage(int ayahs) {
    if (ayahs == 0) {
      return LocaleHelper.isArabic
          ? 'ابدأ بآية واحدة اليوم.'
          : 'Start today with one ayah.';
    }
    if (ayahs < 100) {
      return LocaleHelper.isArabic
          ? 'بداية جميلة، استمر في القراءة.'
          : 'Great start, keep reading daily.';
    }
    if (ayahs < 1000) {
      return LocaleHelper.isArabic
          ? 'تقدم ممتاز، عدد الآيات يزداد.'
          : 'Excellent progress, your ayah count is growing.';
    }
    if (ayahs < 3000) {
      return LocaleHelper.isArabic
          ? 'ما شاء الله، قطعت شوطًا كبيرًا.'
          : 'MashaAllah, you have made strong progress.';
    }
    return LocaleHelper.isArabic
        ? 'ما شاء الله، تقدم عظيم في القرآن.'
        : 'MashaAllah, remarkable Quran progress.';
  }

  bool _isHisnKey(String key) {
    return key.startsWith('s_') ||
        key.startsWith('hisn_') ||
        key.startsWith('supplication_') ||
        key.startsWith('adhkar_');
  }

  Widget _buildContentType(String label, int count) {
    return Column(
      children: [
        Text(
          '$count',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).textTheme.bodyLarge?.color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            fontSize: 12,
            color: Theme.of(context).textTheme.bodySmall?.color,
          ),
        ),
      ],
    );
  }
}
