// lib/screens/content_display_screen.dart
// Full-screen overlay shown when user opens blocked apps

import 'dart:async';
import 'package:flutter/material.dart';

import '../models/content_item.dart';
import '../services/services.dart';
import 'praise_screen.dart';

/// ContentDisplayScreen is the core overlay that interrupts users.
/// Shows Islamic content with a countdown timer.
class ContentDisplayScreen extends StatefulWidget {
  final ContentItem content;
  final int displayDuration;
  final VoidCallback? onClose;
  final VoidCallback? onContinue;

  const ContentDisplayScreen({
    super.key,
    required this.content,
    this.displayDuration = 5,
    this.onClose,
    this.onContinue,
  });

  @override
  State<ContentDisplayScreen> createState() => _ContentDisplayScreenState();
}

class _ContentDisplayScreenState extends State<ContentDisplayScreen>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  Timer? _countdownTimer;
  int _remainingSeconds = 0;
  bool _buttonsVisible = false;

  @override
  void initState() {
    super.initState();
    _remainingSeconds = widget.displayDuration;

    // Fade-in animation
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500), // Slower, calmer fade
    );
    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOut));
    _fadeController.forward();

    // Start countdown for button availability
    _startCountdown();
  }

  void _startCountdown() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 1) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _buttonsVisible = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _handleCloseApp() async {
    // Record statistics
    var stats = StorageService.loadStatistics();
    stats = stats.recordInterruption(
      closedApp: true,
      contentId: widget.content.id,
    );
    await StorageService.saveStatistics(stats);

    // Increment frequency count
    await FrequencyManager().incrementCount();

    // Navigate to praise screen
    if (mounted) {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const PraiseScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 300),
        ),
      );
    }

    // Call callback
    widget.onClose?.call();
  }

  Future<void> _handleContinue() async {
    // Record statistics
    var stats = StorageService.loadStatistics();
    stats = stats.recordInterruption(
      closedApp: false,
      contentId: widget.content.id,
    );
    await StorageService.saveStatistics(stats);

    // Increment frequency count
    await FrequencyManager().incrementCount();

    // Pop the overlay
    if (mounted) {
      Navigator.of(context).pop();
    }

    // Call callback
    widget.onContinue?.call();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // Prevent back button during timer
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
                  Color(0xFF004D40), // Deep emerald green
                  Color(0xFF26A69A), // Muted teal
                ],
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 36,
                ),
                child: Column(
                  children: [
                    _buildHeader(),
                    Expanded(child: _buildContent()),
                    _buildSecondaryText(),
                    const SizedBox(height: 32),
                    _buildButtons(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.only(top: 24.0),
      child: Icon(
        Icons.nightlight_round,
        color: const Color(0xFFE0F2F1).withValues(alpha: 0.3),
        size: 16,
      ),
    );
  }

  Widget _buildContent() {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Arabic text
            if (widget.content.arabic != null) ...[
              Text(
                widget.content.arabic!,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily:
                      'Amiri', // Assuming Amiri is available or default fallback
                  color: Color(0xFFF5F5F5), // Off-white
                  fontSize: 32,
                  height: 1.8,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSecondaryText() {
    return AnimatedOpacity(
      opacity: _buttonsVisible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 1000),
      curve: Curves.easeIn,
      child: const Text(
        "You don't have to open everything.",
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          color: Color(0x80FFFFFF), // Muted white (50%)
          fontWeight: FontWeight.w400,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildButtons() {
    return AnimatedOpacity(
      opacity: _buttonsVisible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOut,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Primary Action: Close and return to calm
          Container(
            width: double.infinity,
            height: 56,
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF004D40).withValues(alpha: 0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: _buttonsVisible ? _handleCloseApp : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(
                  0xFF004D40,
                ).withValues(alpha: 0.8), // Matte dark green
                foregroundColor: const Color(0xFFE0F2F1), // Soft white
                elevation: 0,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.1),
                    width: 1,
                  ),
                ),
                padding: EdgeInsets.zero,
              ),
              child: const Text(
                'Close and return to calm',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Secondary Action: Continue anyway
          TextButton(
            onPressed: _buttonsVisible ? _handleContinue : null,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white.withValues(alpha: 0.4),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
              splashFactory: NoSplash.splashFactory, // No ripple
            ),
            child: const Text(
              'Continue anyway',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
