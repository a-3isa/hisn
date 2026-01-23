// lib/screens/statistics_screen.dart
// Detailed statistics and progress tracking screen

import 'package:flutter/material.dart';

import '../utils/constants.dart';
import '../models/user_statistics.dart';
import '../services/storage_service.dart';
import '../utils/locale_helper.dart';

/// StatisticsScreen shows detailed user progress and statistics.
class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  UserStatistics _stats = UserStatistics.initial();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final stats = await StorageService.loadStatisticsAsync();
    if (mounted) {
      print(stats);
      setState(() {
        _stats = stats;
        _isLoading = false;
      });
    }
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
                  _buildWeeklyStatsCard(),
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _buildOverviewCard() {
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
          // Circular progress
          SizedBox(
            width: 160,
            height: 160,
            child: Stack(
              children: [
                SizedBox(
                  width: 160,
                  height: 160,
                  child: CircularProgressIndicator(
                    value: _stats.closeRate / 100,
                    strokeWidth: 12,
                    backgroundColor: AppConstants.overlayLight,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _getProgressColor(_stats.closeRate),
                    ),
                  ),
                ),
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _stats.closeRateFormatted,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 36,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).textTheme.bodyLarge?.color,
                        ),
                      ),
                      Text(
                        LocaleHelper.isArabic ? 'معدل الإغلاق' : 'Close Rate',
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
          const SizedBox(height: 20),
          // Encouragement
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: AppConstants.primaryGreen.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _stats.encouragementMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getProgressColor(double rate) {
    if (rate >= 70) return AppConstants.success;
    if (rate >= 40) return AppConstants.secondaryGold;
    return AppConstants.warning;
  }

  Widget _buildWeeklyStatsCard() {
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
                LocaleHelper.isArabic ? 'هذا الأسبوع' : 'This Week',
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
                LocaleHelper.isArabic ? 'الإجمالي' : 'Total',
                '${_stats.totalInterruptions}',
                Icons.notifications_active_outlined,
                AppConstants.primaryGreen,
              ),
              _buildStatItem(
                LocaleHelper.isArabic ? 'أغلق' : 'Closed',
                '${_stats.timesClosedApp}',
                Icons.check_circle_outline,
                AppConstants.success,
              ),
              _buildStatItem(
                LocaleHelper.isArabic ? 'اكمل' : 'Continued',
                '${_stats.timesContinued}',
                Icons.arrow_forward,
                AppConstants.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: AppConstants.overlayMedium),
          const SizedBox(height: 16),
          Text(
            LocaleHelper.isArabic ? 'تفاصيل المحتوى' : 'Content Breakdown',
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
    // Count content by type from viewed
    final quranCount = _stats.contentViewed.entries
        .where((e) => e.key.startsWith('q'))
        .fold<int>(0, (sum, e) => sum + e.value);
    final supplicationCount = _stats.contentViewed.entries
        .where((e) => e.key.startsWith('s'))
        .fold<int>(0, (sum, e) => sum + e.value);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _buildContentType(
          LocaleHelper.isArabic ? '📖 قرآن' : '📖 Quran',
          quranCount,
        ),
        _buildContentType(
          LocaleHelper.isArabic ? '🤲 دعاء' : '🤲 Dua',
          supplicationCount,
        ),
      ],
    );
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
