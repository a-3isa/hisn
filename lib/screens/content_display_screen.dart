// lib/screens/content_display_screen.dart
// Full-screen overlay shown when user opens blocked apps

import 'dart:async';
import 'package:flutter/material.dart';

import '../utils/constants.dart';
import '../utils/themes.dart';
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
  late AnimationController _timerController;
  late Animation<double> _fadeAnimation;
  Timer? _countdownTimer;
  int _remainingSeconds = 0;
  bool _buttonsVisible = false;

  final TimingService _timingService = TimingService();

  @override
  void initState() {
    super.initState();
    _remainingSeconds = widget.displayDuration;

    // Fade-in animation
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOut));
    _fadeController.forward();

    // Timer animation
    _timerController = AnimationController(
      vsync: this,
      duration: Duration(seconds: widget.displayDuration),
    );
    _timerController.forward();

    // Start countdown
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
    _timerController.dispose();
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

  List<Color> _getTimeBasedGradient() {
    final category = _timingService.getCurrentTimeCategory();

    switch (category) {
      case 'morning_motivation':
        return [AppConstants.primaryGreen, AppConstants.backgroundDark];
      case 'midday_focus':
        return [
          const Color(0xFF1E88E5), // Blue
          AppConstants.backgroundDark,
        ];
      case 'afternoon_perseverance':
        return [
          const Color(0xFFFF8F00), // Amber
          const Color(0xFF6A1B9A), // Purple
        ];
      case 'evening_gratitude':
        return [
          AppConstants.secondaryGold,
          const Color(0xFF4A148C), // Deep purple
        ];
      case 'night_peace':
        return [
          const Color(0xFF1A237E), // Deep blue
          Colors.black,
        ];
      default:
        return [AppConstants.primaryGreen, AppConstants.backgroundDark];
    }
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
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: _getTimeBasedGradient(),
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 20),
                    Expanded(child: _buildContent()),
                    const SizedBox(height: 20),
                    _buildTimer(),
                    const SizedBox(height: 24),
                    _buildButtons(),
                    const SizedBox(height: 16),
                    _buildAdSpace(),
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
    return Column(
      children: [
        // Logo and title
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.shield_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'HESN',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 18,
                fontWeight: FontWeight.w600,
                letterSpacing: 3,
                color: Colors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Time label
        Text(
          _timingService.getTimeLabel(),
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            color: Colors.white.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Content type badge
          _buildTypeBadge(),
          const SizedBox(height: 16),

          // Reference
          Text(
            widget.content.reference,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              color: Colors.white.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 24),

          // Arabic text (if available)
          if (widget.content.arabic != null) ...[
            Text(
              widget.content.arabic!,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
              style: AppThemes.arabicLarge.copyWith(
                color: Colors.white,
                fontSize: 32,
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Transliteration (if available)
          if (widget.content.transliteration != null) ...[
            Text(
              widget.content.transliteration!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                fontStyle: FontStyle.italic,
                color: Colors.white.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // English translation
          Text(
            widget.content.english,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 20,
              fontWeight: FontWeight.w400,
              color: Colors.white,
              height: 1.6,
            ),
          ),

          // Source (if available and different from reference)
          if (widget.content.source != null &&
              widget.content.source != widget.content.reference) ...[
            const SizedBox(height: 16),
            Text(
              '— ${widget.content.source}',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.5),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTypeBadge() {
    String emoji;
    String label;
    Color badgeColor;

    switch (widget.content.type) {
      case 'quran':
        emoji = '☪️';
        label = 'QURAN';
        badgeColor = AppConstants.primaryGreen;
        break;
      case 'hadith':
        emoji = '📿';
        label = 'HADITH';
        badgeColor = AppConstants.secondaryGold;
        break;
      case 'wisdom':
        emoji = '💭';
        label = 'WISDOM';
        badgeColor = AppConstants.backgroundMid;
        break;
      default:
        emoji = '📖';
        label = widget.content.type.toUpperCase();
        badgeColor = AppConstants.textSecondary;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: badgeColor.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              letterSpacing: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimer() {
    if (_buttonsVisible) {
      return const SizedBox.shrink();
    }

    return Column(
      children: [
        SizedBox(
          width: 80,
          height: 80,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Background ring
              SizedBox(
                width: 80,
                height: 80,
                child: CircularProgressIndicator(
                  value: 1,
                  strokeWidth: 4,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Colors.white.withValues(alpha: 0.2),
                  ),
                ),
              ),
              // Progress ring
              SizedBox(
                width: 80,
                height: 80,
                child: AnimatedBuilder(
                  animation: _timerController,
                  builder: (context, child) {
                    return CircularProgressIndicator(
                      value: _timerController.value,
                      strokeWidth: 4,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppConstants.secondaryGold,
                      ),
                    );
                  },
                ),
              ),
              // Countdown text
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$_remainingSeconds',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    'sec',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Take a moment to reflect...',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            color: Colors.white.withValues(alpha: 0.5),
          ),
        ),
      ],
    );
  }

  Widget _buildButtons() {
    if (!_buttonsVisible) {
      return const SizedBox(height: 64); // Placeholder space
    }

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - value)),
            child: Row(
              children: [
                // Close App button (primary)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _handleCloseApp,
                    icon: const Icon(Icons.home_rounded),
                    label: const Text('Close App'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConstants.primaryGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                // Continue button (secondary)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _handleContinue,
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('Continue'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAdSpace() {
    return Container(
      width: 320,
      height: 50,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Center(
        child: Text(
          'Ad space',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            color: Colors.white.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }
}
