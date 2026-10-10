// lib/screens/praise_screen.dart
// Reward screen shown after user closes a blocked app

import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

import '../utils/constants.dart';
import '../utils/locale_helper.dart';
import 'home_screen.dart';

/// PraiseScreen rewards users for closing distracting apps.
class PraiseScreen extends StatefulWidget {
  const PraiseScreen({super.key});

  @override
  State<PraiseScreen> createState() => _PraiseScreenState();
}

class _PraiseScreenState extends State<PraiseScreen>
    with TickerProviderStateMixin {
  late AnimationController _bounceController;
  late AnimationController _fadeController;
  late Animation<double> _bounceAnimation;
  late Animation<double> _fadeAnimation;
  Timer? _countdownTimer;
  int _countdown = 3;
  Map<String, String> _praiseMessage = {};
  List<Map<String, dynamic>> _activities = [];
  final Random _random = Random();

  @override
  void initState() {
    super.initState();

    // Select random praise message
    _praiseMessage = AppConstants
        .praiseMessages[_random.nextInt(AppConstants.praiseMessages.length)];

    // Select 4 random activities
    final shuffled = List<Map<String, dynamic>>.from(
      AppConstants.alternativeActivities,
    )..shuffle();
    _activities = shuffled.take(4).toList();

    // Fade-in animation
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOut));
    _fadeController.forward();

    // Bounce animation for star
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _bounceAnimation = Tween<double>(begin: 0.9, end: 1.1).animate(
      CurvedAnimation(parent: _bounceController, curve: Curves.easeInOut),
    );
    _bounceController.repeat(reverse: true);

    // Start countdown
    _startCountdown();
  }

  void _startCountdown() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdown > 1) {
        setState(() => _countdown--);
      } else {
        timer.cancel();
        _navigateToHome();
      }
    });
  }

  void _navigateToHome() {
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const HomeScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 300),
        ),
        (route) => false,
      );
    }
  }

  @override
  void dispose() {
    _bounceController.dispose();
    _fadeController.dispose();
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Scaffold(
          body: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppConstants.primaryGreen,
                  AppConstants.backgroundMid,
                  AppConstants.backgroundDark,
                ],
              ),
            ),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: 20),

                    // Animated star
                    ScaleTransition(
                      scale: _bounceAnimation,
                      child: const Text('✨', style: TextStyle(fontSize: 80)),
                    ),
                    const SizedBox(height: 24),

                    // Praise message
                    Text(
                      LocaleHelper.isArabic
                          ? (_praiseMessage['ar'] ?? '')
                          : (_praiseMessage['en'] ?? ''),
                      style: TextStyle(
                        fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.3,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),

                    Text(
                      LocaleHelper.isArabic
                          ? 'بارك الله فيك، زادك الله ثباتاً'
                          : 'May Allah bless your discipline',
                      style: TextStyle(
                        fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        fontSize: 16,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                      textAlign: TextAlign.center,
                      textDirection: LocaleHelper.isArabic
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                    ),
                    const SizedBox(height: 32),

                    // Divider
                    Container(
                      width: 60,
                      height: 2,
                      decoration: BoxDecoration(
                        color: AppConstants.secondaryGold,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Activities card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            LocaleHelper.isArabic
                                ? 'بدلاً من ذلك، يمكنك:'
                                : 'Instead, you could:',
                            style: TextStyle(
                              fontFamily: LocaleHelper.isArabic
                                  ? 'Amiri'
                                  : 'Inter',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                            textDirection: LocaleHelper.isArabic
                                ? TextDirection.rtl
                                : TextDirection.ltr,
                          ),
                          const SizedBox(height: 16),
                          ..._activities.map(
                            (activity) => _buildActivityRow(
                              activity['icon'] as String,
                              LocaleHelper.isArabic
                                  ? (activity['titleAr'] as String)
                                  : (activity['title'] as String),
                              LocaleHelper.isArabic
                                  ? (activity['durationAr'] as String)
                                  : (activity['duration'] as String),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 40),

                    // Countdown
                    Text(
                      LocaleHelper.isArabic
                          ? LocaleHelper.localizeDigits(
                              'العودة للرئيسية خلال $_countdown...',
                            )
                          : 'Returning home in $_countdown...',
                      style: TextStyle(
                        fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.5),
                      ),
                      textDirection: LocaleHelper.isArabic
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                    ),
                    const SizedBox(height: 16),

                    // Skip button
                    TextButton(
                      onPressed: _navigateToHome,
                      child: Text(
                        LocaleHelper.isArabic
                            ? 'الذهاب للرئيسية الآن'
                            : 'Go to Home Now',
                        style: TextStyle(
                          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                          color: Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActivityRow(String icon, String title, String duration) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Text(icon, style: const TextStyle(fontSize: 24)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                fontSize: 15,
                color: Colors.white,
              ),
            ),
          ),
          Text(
            duration,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              color: Colors.white.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}
