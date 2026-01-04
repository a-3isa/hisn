// lib/widgets/empty_state.dart
// Reusable empty state widget

import 'package:flutter/material.dart';

import '../utils/constants.dart';

/// EmptyState displays when no content is available.
class EmptyState extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;
  final Widget? action;
  final Color? iconColor;

  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
    this.action,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: AppConstants.overlayLight,
                borderRadius: BorderRadius.circular(25),
              ),
              child: Icon(
                icon,
                size: 50,
                color: iconColor ?? AppConstants.textSecondary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                color: AppConstants.textSecondary,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            if (action != null) ...[const SizedBox(height: 32), action!],
          ],
        ),
      ),
    );
  }
}

/// NoAppsSelected shows when user hasn't selected any apps.
class NoAppsSelected extends StatelessWidget {
  final VoidCallback onAddApps;

  const NoAppsSelected({super.key, required this.onAddApps});

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.apps_rounded,
      iconColor: AppConstants.primaryGreen,
      title: 'No Apps Selected',
      message:
          'Start protecting your focus by adding apps you want to monitor.',
      action: ElevatedButton.icon(
        onPressed: onAddApps,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Apps'),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppConstants.primaryGreen,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

/// NoStatisticsYet shows when no statistics have been recorded.
class NoStatisticsYet extends StatelessWidget {
  const NoStatisticsYet({super.key});

  @override
  Widget build(BuildContext context) {
    return const EmptyState(
      icon: Icons.bar_chart_rounded,
      title: 'No Statistics Yet',
      message:
          'Start using Hesn to track your digital discipline. Your journey begins with a single interruption!',
    );
  }
}
