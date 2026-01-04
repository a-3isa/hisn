// lib/widgets/two_button_layout.dart
// Reusable two-button layout with animation

import 'package:flutter/material.dart';

import '../utils/constants.dart';

/// TwoButtonLayout displays two equal-width buttons with proper styling.
class TwoButtonLayout extends StatefulWidget {
  final String primaryLabel;
  final String secondaryLabel;
  final IconData primaryIcon;
  final IconData secondaryIcon;
  final VoidCallback onPrimaryPressed;
  final VoidCallback onSecondaryPressed;
  final bool animate;

  const TwoButtonLayout({
    super.key,
    required this.primaryLabel,
    required this.secondaryLabel,
    required this.primaryIcon,
    required this.secondaryIcon,
    required this.onPrimaryPressed,
    required this.onSecondaryPressed,
    this.animate = true,
  });

  @override
  State<TwoButtonLayout> createState() => _TwoButtonLayoutState();
}

class _TwoButtonLayoutState extends State<TwoButtonLayout>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: AppConstants.animationNormal,
    );

    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
          CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
        );

    if (widget.animate) {
      _animationController.forward();
    } else {
      _animationController.value = 1;
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Row(
          children: [
            // Primary button (green, prominent)
            Expanded(
              child: ElevatedButton.icon(
                onPressed: widget.onPrimaryPressed,
                icon: Icon(widget.primaryIcon),
                label: Text(widget.primaryLabel),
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
            // Secondary button (gray)
            Expanded(
              child: ElevatedButton.icon(
                onPressed: widget.onSecondaryPressed,
                icon: Icon(widget.secondaryIcon),
                label: Text(widget.secondaryLabel),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.overlayMedium,
                  foregroundColor: AppConstants.textPrimary,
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
  }
}
