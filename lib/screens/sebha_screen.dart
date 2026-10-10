// lib/screens/sebha_screen.dart
// Sebha (tasbih) screen: count touches, persist count, reset.

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/storage_service.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';

/// SebhaScreen provides a digital tasbih: tap to count, count is saved, reset to zero.
class SebhaScreen extends StatefulWidget {
  const SebhaScreen({super.key});

  @override
  State<SebhaScreen> createState() => _SebhaScreenState();
}

class _SebhaScreenState extends State<SebhaScreen> {
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _loadCount();
  }

  void _loadCount() {
    final saved = StorageService.loadSebhaCount();
    if (mounted) {
      setState(() => _count = saved);
    }
  }

  Future<void> _increment() async {
    await HapticFeedback.lightImpact();
    final next = _count + 1;
    // The user may have left the screen during the haptic await; setState on a
    // disposed State throws a null check error. Still persist the tap.
    if (mounted) setState(() => _count = next);
    await StorageService.saveSebhaCount(next);
  }

  Future<void> _reset() async {
    await HapticFeedback.mediumImpact();
    if (mounted) setState(() => _count = 0);
    await StorageService.saveSebhaCount(0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          LocaleHelper.isArabic ? 'سبحة' : 'Sebha',
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            fontWeight: FontWeight.bold,
            fontSize: 22,
            color: Colors.white,
            letterSpacing: LocaleHelper.isArabic ? 0 : 0.5,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppConstants.backgroundDark.withValues(alpha: 0.7),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppConstants.backgroundDark,
              AppConstants.primaryGreen.withValues(alpha: 0.15),
              AppConstants.backgroundDark,
            ],
            stops: const [0.0, 0.5, 1.0],
          ),
        ),
        child: GestureDetector(
          onTap: _increment,
          behavior: HitTestBehavior.opaque,
          child: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 24),
                // Count label
                Text(
                  LocaleHelper.isArabic ? 'العدد' : 'Count',
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    fontSize: 18,
                    color: AppConstants.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                // Big count number
                Text(
                  '$_count',
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    fontSize: 56,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.primaryGreen,
                  ),
                ),
                const Spacer(),
                // Tap area (full screen tap also increments)
                Center(
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppConstants.primaryGreen.withValues(alpha: 0.4),
                          AppConstants.primaryGreen.withValues(alpha: 0.2),
                        ],
                      ),
                      border: Border.all(
                        color: AppConstants.primaryGreen.withValues(alpha: 0.6),
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppConstants.primaryGreen.withValues(alpha: 0.3),
                          blurRadius: 24,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.touch_app_rounded,
                      size: 72,
                      color: AppConstants.primaryGreen.withValues(alpha: 0.9),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  LocaleHelper.isArabic ? 'اضغط للعد' : 'Tap to count',
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    fontSize: 16,
                    color: AppConstants.textSecondary,
                  ),
                ),
                const Spacer(),
                // Reset button
                Padding(
                  padding: const EdgeInsets.only(bottom: 32),
                  child: TextButton.icon(
                    onPressed: _count == 0 ? null : _reset,
                    icon: const Icon(Icons.refresh_rounded, size: 22),
                    label: Text(
                      LocaleHelper.isArabic ? 'إعادة' : 'Reset',
                      style: TextStyle(
                        fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppConstants.secondaryGold,
                      disabledForegroundColor:
                          AppConstants.textSecondary.withValues(alpha: 0.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        

      ),
    );
    
  }
}
