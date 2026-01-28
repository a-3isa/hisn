import 'package:flutter/material.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';

class QiblaScreen extends StatelessWidget {
  const QiblaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      appBar: AppBar(
        title: Text(
          LocaleHelper.isArabic ? 'القبلة' : 'Qibla',
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.explore_rounded,
              size: 80,
              color: AppConstants.primaryGreen.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 24),
            Text(
              LocaleHelper.isArabic ? 'قريباً' : 'Coming Soon',
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppConstants.secondaryGold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              LocaleHelper.isArabic
                  ? 'نعمل حالياً على تطوير ميزة تحديد القبلة'
                  : 'We are working on the Qibla finder feature',
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                fontSize: 14,
                color: AppConstants.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
