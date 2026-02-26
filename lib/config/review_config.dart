// lib/config/review_config.dart
// Store listing IDs for in_app_review openStoreListing().
// Android: uses app package automatically (applicationId in android/app/build.gradle.kts).
// iOS: numeric App Store ID from App Store Connect → General → App Information → Apple ID.

/// Configuration for the in-app review prompt (008-app-review-popup).
class ReviewConfig {
  ReviewConfig._();

  /// iOS only. Get from App Store Connect: your app → General → App Information → Apple ID (numeric).
  /// Replace with your actual ID before release; use a placeholder until then.
  static const String iosAppStoreId = '6758803149';
}
