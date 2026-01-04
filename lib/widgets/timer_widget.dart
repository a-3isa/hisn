// lib/widgets/timer_widget.dart
// Circular countdown timer widget with progress ring

import 'dart:async';
import 'package:flutter/material.dart';

import '../utils/constants.dart';

/// TimerWidget displays a circular countdown timer.
class TimerWidget extends StatefulWidget {
  final int durationSeconds;
  final VoidCallback onComplete;
  final Color progressColor;
  final Color backgroundColor;
  final double size;

  const TimerWidget({
    super.key,
    required this.durationSeconds,
    required this.onComplete,
    this.progressColor = AppConstants.secondaryGold,
    this.backgroundColor = AppConstants.overlayLight,
    this.size = 80,
  });

  @override
  State<TimerWidget> createState() => _TimerWidgetState();
}

class _TimerWidgetState extends State<TimerWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Timer _countdownTimer;
  int _remainingSeconds = 0;

  @override
  void initState() {
    super.initState();
    _remainingSeconds = widget.durationSeconds;

    // Animation controller for smooth progress
    _controller = AnimationController(
      vsync: this,
      duration: Duration(seconds: widget.durationSeconds),
    );
    _controller.forward();

    // Countdown timer
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
        widget.onComplete();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _countdownTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background ring
          SizedBox(
            width: widget.size,
            height: widget.size,
            child: CircularProgressIndicator(
              value: 1,
              strokeWidth: 4,
              valueColor: AlwaysStoppedAnimation<Color>(widget.backgroundColor),
            ),
          ),
          // Progress ring
          SizedBox(
            width: widget.size,
            height: widget.size,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                return CircularProgressIndicator(
                  value: _controller.value,
                  strokeWidth: 4,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    widget.progressColor,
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
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: widget.size * 0.3,
                  fontWeight: FontWeight.w700,
                  color: AppConstants.textPrimary,
                ),
              ),
              Text(
                'sec',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: widget.size * 0.12,
                  color: AppConstants.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
