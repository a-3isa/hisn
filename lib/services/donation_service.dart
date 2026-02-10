// lib/services/donation_service.dart
// Single entry point for donations. UI calls this service only; it does not
// depend on Paymob or Fawry directly. Gateways are enabled via DonationConfig.

import '../config/donation_config.dart';
import 'paymob_service.dart';
import 'fawry_service.dart';
import '../utils/error_handler.dart';

/// Result of initiating a donation (get checkout URL for WebView).
class DonationCheckoutResult {
  final bool isSuccess;
  final String? checkoutUrl;
  final String? errorMessage;
  final DonationGateway gateway;

  DonationCheckoutResult._({
    required this.isSuccess,
    this.checkoutUrl,
    this.errorMessage,
    required this.gateway,
  });

  factory DonationCheckoutResult.success(String url, DonationGateway g) =>
      DonationCheckoutResult._(isSuccess: true, checkoutUrl: url, gateway: g);
  factory DonationCheckoutResult.failure(String error, DonationGateway g) =>
      DonationCheckoutResult._(isSuccess: false, errorMessage: error, gateway: g);
}

/// Which gateway was used (for parsing callback).
enum DonationGateway { paymob, fawry }

/// Result of parsing WebView redirect/callback URL.
class DonationCallbackResult {
  final bool isSuccess;
  final bool isFailure;
  final bool isCancelled;
  final bool isPending;
  final String? errorMessage;

  DonationCallbackResult._({
    required this.isSuccess,
    required this.isFailure,
    required this.isCancelled,
    required this.isPending,
    this.errorMessage,
  });

  factory DonationCallbackResult.success() =>
      DonationCallbackResult._(isSuccess: true, isFailure: false, isCancelled: false, isPending: false);
  factory DonationCallbackResult.failure(String message) =>
      DonationCallbackResult._(isSuccess: false, isFailure: true, isCancelled: false, isPending: false, errorMessage: message);
  factory DonationCallbackResult.cancelled() =>
      DonationCallbackResult._(isSuccess: false, isFailure: false, isCancelled: true, isPending: false);
  factory DonationCallbackResult.pending() =>
      DonationCallbackResult._(isSuccess: false, isFailure: false, isCancelled: false, isPending: true);
}

/// Donation service: gateway-agnostic API for the UI.
/// - donateWithPaymob(amount) → checkout URL or error
/// - donateWithFawry(amount) → checkout URL or error
/// - parseCallback(url, gateway) → success / failure / cancel / pending
class DonationService {
  static final DonationService _instance = DonationService._internal();
  factory DonationService() => _instance;
  DonationService._internal();

  final PaymobService _paymob = PaymobService();
  final FawryService _fawry = FawryService();

  /// Default billing/customer data for donation (no feature unlock).
  static String get _defaultBillingDataJson {
    return '{"apartment":"NA","email":"donor@hisn.app","floor":"NA","first_name":"Donor","street":"NA","building":"NA","phone_number":"+201000000000","shipping_method":"NA","postal_code":"NA","city":"NA","country":"EG","last_name":"Support","state":"NA"}';
  }

  /// Start Paymob donation flow. Returns URL to open in WebView, or error.
  /// When DonationConfig.paymobComingSoon is true, returns "Soon" (no checkout).
  Future<DonationCheckoutResult> donateWithPaymob(int amountEgp) async {
    if (!DonationConfig.paymobEnabled) {
      ErrorHandler.logWarning('DonationService: Paymob is disabled in config');
      return DonationCheckoutResult.failure('Payment method not available', DonationGateway.paymob);
    }
    if (DonationConfig.paymobComingSoon) {
      return DonationCheckoutResult.failure('Soon', DonationGateway.paymob);
    }
    try {
      final result = await _paymob.getCheckoutUrl(
        amountEgp: amountEgp,
        billingDataJson: _defaultBillingDataJson,
      );
      if (result.isSuccess && result.checkoutUrl != null) {
        return DonationCheckoutResult.success(result.checkoutUrl!, DonationGateway.paymob);
      }
      return DonationCheckoutResult.failure(
        result.errorMessage ?? 'Failed to start payment',
        DonationGateway.paymob,
      );
    } catch (e) {
      ErrorHandler.logError('DonationService: donateWithPaymob', error: e);
      return DonationCheckoutResult.failure('Something went wrong. Please try again.', DonationGateway.paymob);
    }
  }

  /// Start Fawry online donation flow. Returns URL to open in WebView, or error.
  /// When DonationConfig.fawryComingSoon is true, returns "Soon" (no checkout).
  Future<DonationCheckoutResult> donateWithFawry(
    int amountEgp, {
    String returnUrl = 'https://hisn.app/donation/return',
    String customerEmail = 'donor@hisn.app',
    String customerMobile = '+201000000000',
  }) async {
    if (!DonationConfig.fawryEnabled) {
      ErrorHandler.logWarning('DonationService: Fawry is disabled in config');
      return DonationCheckoutResult.failure('Payment method not available', DonationGateway.fawry);
    }
    if (DonationConfig.fawryComingSoon) {
      return DonationCheckoutResult.failure('Soon', DonationGateway.fawry);
    }
    try {
      final result = await _fawry.getCheckoutUrl(
        amountEgp: amountEgp,
        customerEmail: customerEmail,
        customerMobile: customerMobile,
        returnUrl: returnUrl,
      );
      if (result.isSuccess && result.checkoutUrl != null) {
        return DonationCheckoutResult.success(result.checkoutUrl!, DonationGateway.fawry);
      }
      return DonationCheckoutResult.failure(
        result.errorMessage ?? 'Failed to start payment',
        DonationGateway.fawry,
      );
    } catch (e) {
      ErrorHandler.logError('DonationService: donateWithFawry', error: e);
      return DonationCheckoutResult.failure('Something went wrong. Please try again.', DonationGateway.fawry);
    }
  }

  /// Parse WebView redirect/callback URL and return unified result.
  DonationCallbackResult parseCallback(String url, DonationGateway gateway) {
    if (gateway == DonationGateway.paymob) {
      final r = _paymob.parsePaymentResult(url);
      if (r.isSuccess) return DonationCallbackResult.success();
      if (r.isFailure) return DonationCallbackResult.failure(r.errorMessage ?? 'Payment failed');
      return DonationCallbackResult.pending();
    }
    if (gateway == DonationGateway.fawry) {
      final r = _fawry.parsePaymentResult(url);
      if (r.isSuccess) return DonationCallbackResult.success();
      if (r.isFailure) return DonationCallbackResult.failure(r.errorMessage ?? 'Payment failed');
      if (r.isCancelled) return DonationCallbackResult.cancelled();
      return DonationCallbackResult.pending();
    }
    return DonationCallbackResult.pending();
  }

  /// List of enabled gateways for the payment method selector.
  List<DonationGateway> get enabledGateways {
    final list = <DonationGateway>[];
    if (DonationConfig.paymobEnabled) list.add(DonationGateway.paymob);
    if (DonationConfig.fawryEnabled) list.add(DonationGateway.fawry);
    return list;
  }
}
