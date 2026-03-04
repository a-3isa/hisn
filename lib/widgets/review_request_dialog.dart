// lib/widgets/review_request_dialog.dart
// In-app review prompt dialog (008-app-review-popup): localized title, message, Review / Later.

import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';

import '../config/review_config.dart';
import '../l10n/generated/app_localizations.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';

/// Shows a dialog asking the user to rate the app. Call [showReviewRequestDialog]
/// when eligible (e.g. after delay on home) or when user taps Support. On "Rate
/// on Store": tries native in-app review first (user rates inside the app, sent
/// to store directly); if unavailable, opens store listing. On "Maybe Later"
/// sets dismissed and last_dismissed_at_count.
Future<void> showReviewRequestDialog(BuildContext context) async {
  if (!context.mounted) return;
  final l10n = AppLocalizations.of(context)!;
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      backgroundColor: isDark ? AppConstants.backgroundDark : AppConstants.backgroundLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        l10n.reviewPromptTitle,
        style: TextStyle(
          color: isDark ? AppConstants.textPrimary : AppConstants.textPrimaryLight,
          fontSize: 20,
        ),
      ),
      content: Text(
        l10n.reviewPromptMessage,
        style: TextStyle(
          color: isDark ? AppConstants.textSecondary : AppConstants.textSecondaryLight,
          fontSize: 16,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => _onLater(context),
          child: Text(l10n.reviewPromptLater),
        ),
        FilledButton(
          onPressed: () => _onRate(context),
          child: Text(l10n.reviewPromptRate),
        ),
      ],
    ),
  );
}

Future<void> _onLater(BuildContext context) async {
  Navigator.of(context).pop();
  final count = StorageService.getReviewMainAppOpenCount();
  await StorageService.setReviewPromptStatus(StorageService.reviewStatusDismissed);
  await StorageService.setReviewPromptLastDismissedCount(count);
}

Future<void> _onRate(BuildContext context) async {
  Navigator.of(context).pop();
  final inAppReview = InAppReview.instance;
  try {
    // Prefer native in-app review (user rates inside the app, sent to store directly).
    if (await inAppReview.isAvailable()) {
      await inAppReview.requestReview();
      await StorageService.setReviewPromptStatus(StorageService.reviewStatusAccepted);
      return;
    }
  } catch (_) {
    // requestReview not available or failed; fall back to store listing.
  }
  // Fallback: open store listing (e.g. when in-app review quota exceeded or unavailable).
  // Android: appStoreId is ignored; opens Play Store for current app. iOS: uses ReviewConfig.iosAppStoreId.
  try {
    await inAppReview.openStoreListing(appStoreId: ReviewConfig.iosAppStoreId);
    await StorageService.setReviewPromptStatus(StorageService.reviewStatusAccepted);
  } catch (_) {
    final count = StorageService.getReviewMainAppOpenCount();
    await StorageService.setReviewPromptStatus(StorageService.reviewStatusDismissed);
    await StorageService.setReviewPromptLastDismissedCount(count);
  }
}
