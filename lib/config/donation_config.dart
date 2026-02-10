// lib/config/donation_config.dart
// Donation feature configuration: amounts, enabled gateways, and wording.
// Play Store: Use "Donate" / "Support" / "Optional" only.

/// Configuration for the voluntary donation / support feature.
class DonationConfig {
  DonationConfig._();

  static const List<int> amountsEgp = [50, 100, 200, 500];
  static const bool paymobEnabled = true;
  static const bool fawryEnabled = true;

  /// When true, Paymob is shown in the UI with "Soon" and checkout is disabled.
  static const bool paymobComingSoon = true;

  /// When true, Fawry is shown in the UI with "Soon" and checkout is disabled.
  static const bool fawryComingSoon = true;

  static const String currency = 'EGP';
}
