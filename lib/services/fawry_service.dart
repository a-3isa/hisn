// lib/services/fawry_service.dart
// Fawry online (FawryPay) payment integration for donations.
//
// COMPLETE IMPLEMENTATION BELOW IS COMMENTED OUT.
// When ready: set DonationConfig.fawryComingSoon = false and uncomment
// the implementation block in getCheckoutUrl (and the required imports).

import '../utils/error_handler.dart';
import '../config/donation_config.dart';

// --- Uncomment when enabling Fawry ---
// import 'dart:convert';
// import 'package:http/http.dart' as http;
// import 'package:crypto/crypto.dart';

/// Fawry online (FawryPay) donation flow.
/// When DonationConfig.fawryComingSoon is true, getCheckoutUrl returns "Soon".
class FawryService {
  // --- CONFIG: Replace with your FawryPay credentials (or use backend). ---
  // static const String _baseUrl = 'https://atfawry.fawrystaging.com';
  // static const String _chargePath = '/ECommerceWeb/Fawry/payments/charge';
  // static const String _merchantCode = 'YOUR_FAWRY_MERCHANT_CODE';
  // static const String _secureKey = 'YOUR_FAWRY_SECURE_KEY';

  /// Builds Fawry signature for Express Checkout (hosted).
  /// Formula: SHA256(merchantCode + merchantRefNum + customerProfileId + returnUrl + itemId + quantity + price + secureKey)
  /// Price must be two decimals, e.g. "50.00". customerProfileId empty string if not used.
  // static String _buildSignature({
  //   required String merchantCode,
  //   required String merchantRefNum,
  //   required String customerProfileId,
  //   required String returnUrl,
  //   required String itemId,
  //   required int quantity,
  //   required String priceTwoDecimals,
  //   required String secureKey,
  // }) {
  //   final raw = merchantCode +
  //       merchantRefNum +
  //       customerProfileId +
  //       returnUrl +
  //       itemId +
  //       quantity.toString() +
  //       priceTwoDecimals +
  //       secureKey;
  //   final bytes = utf8.encode(raw);
  //   final digest = sha256.convert(bytes);
  //   return digest.toString();
  // }

  /// Returns the FawryPay hosted checkout URL for the given donation amount.
  /// In production, create the charge on your backend and return only the redirect URL.
  Future<FawryCheckoutResult> getCheckoutUrl({
    required int amountEgp,
    required String customerEmail,
    required String customerMobile,
    required String returnUrl,
  }) async {
    if (DonationConfig.fawryComingSoon) {
      return FawryCheckoutResult.failure('Soon');
    }

    // ========== COMPLETE IMPLEMENTATION (COMMENTED OUT) ==========
    // To enable Fawry:
    // 1. Set DonationConfig.fawryComingSoon = false in lib/config/donation_config.dart
    // 2. Uncomment the imports at the top (dart:convert, http, crypto)
    // 3. Uncomment _buildSignature and the _baseUrl/_chargePath/_merchantCode/_secureKey constants above
    // 4. Uncomment the block below. In production, move charge creation to your backend.
    /*
    try {
      final merchantRefNum = 'hisn_don_${DateTime.now().millisecondsSinceEpoch}';
      final amountStr = amountEgp.toStringAsFixed(2);
      const itemId = 'donation_1';
      const quantity = 1;
      const customerProfileId = '';

      final signature = _buildSignature(
        merchantCode: _merchantCode,
        merchantRefNum: merchantRefNum,
        customerProfileId: customerProfileId,
        returnUrl: returnUrl,
        itemId: itemId,
        quantity: quantity,
        priceTwoDecimals: amountStr,
        secureKey: _secureKey,
      );

      final chargeItems = [
        {
          'itemId': itemId,
          'description': 'Donation to Hisn App - Voluntary support',
          'price': amountEgp.toDouble(),
          'quantity': quantity,
        }
      ];

      final body = {
        'merchantCode': _merchantCode,
        'merchantRefNum': merchantRefNum,
        'customerMobile': customerMobile,
        'customerEmail': customerEmail,
        'customerName': 'Donor',
        'customerProfileId': customerProfileId.isEmpty ? null : customerProfileId,
        'language': 'en-gb',
        'chargeItems': chargeItems,
        'returnUrl': returnUrl,
        'paymentExpiry': (DateTime.now().millisecondsSinceEpoch + 3600000).toString(),
        'description': 'Voluntary donation - Hisn App Support',
        'signature': signature,
      };

      final response = await http.post(
        Uri.parse('$_baseUrl$_chargePath'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final redirectUrl = data['redirectUrl'] as String? ??
            data['paymentUrl'] as String? ??
            data['url'] as String?;
        if (redirectUrl != null && redirectUrl.isNotEmpty) {
          return FawryCheckoutResult.success(redirectUrl);
        }
      }
      ErrorHandler.logError('FawryService: charge failed', error: '${response.statusCode} ${response.body}');
      return FawryCheckoutResult.failure('Could not start Fawry payment');
    } catch (e) {
      ErrorHandler.logError('FawryService: getCheckoutUrl error', error: e);
      return FawryCheckoutResult.failure('Network error. Please try again.');
    }
    */

    return FawryCheckoutResult.failure('Soon');
  }

  /// Parses the return URL from FawryPay WebView redirect.
  /// Success: statusCode=200 and/or orderStatus=PAID. Failure: other statusCode or error params.
  FawryPaymentResult parsePaymentResult(String url) {
    try {
      final uri = Uri.parse(url);
      final statusCode = uri.queryParameters['statusCode'] ?? uri.queryParameters['status'];
      final orderStatus = uri.queryParameters['orderStatus']?.toUpperCase();
      final statusDesc = uri.queryParameters['statusDescription'] ?? uri.queryParameters['message'] ?? '';

      if (statusCode == '200' || orderStatus == 'PAID') {
        return FawryPaymentResult.success();
      }
      if (statusCode != null && statusCode != '200') {
        return FawryPaymentResult.failure(statusDesc.isNotEmpty ? statusDesc : 'Payment failed');
      }
      if (url.contains('cancel') || url.contains('return')) {
        return FawryPaymentResult.cancelled();
      }
      return FawryPaymentResult.pending();
    } catch (e) {
      ErrorHandler.logError('FawryService: parse result', error: e);
      return FawryPaymentResult.failure('Unable to process payment result');
    }
  }
}

class FawryCheckoutResult {
  final bool isSuccess;
  final String? checkoutUrl;
  final String? errorMessage;

  FawryCheckoutResult._({required this.isSuccess, this.checkoutUrl, this.errorMessage});
  factory FawryCheckoutResult.success(String url) => FawryCheckoutResult._(isSuccess: true, checkoutUrl: url);
  factory FawryCheckoutResult.failure(String error) => FawryCheckoutResult._(isSuccess: false, errorMessage: error);
}

class FawryPaymentResult {
  final bool isSuccess;
  final bool isFailure;
  final bool isCancelled;
  final bool isPending;
  final String? errorMessage;

  FawryPaymentResult._({
    required this.isSuccess,
    required this.isFailure,
    required this.isCancelled,
    required this.isPending,
    this.errorMessage,
  });

  factory FawryPaymentResult.success() => FawryPaymentResult._(isSuccess: true, isFailure: false, isCancelled: false, isPending: false);
  factory FawryPaymentResult.failure(String message) => FawryPaymentResult._(isSuccess: false, isFailure: true, isCancelled: false, isPending: false, errorMessage: message);
  factory FawryPaymentResult.cancelled() => FawryPaymentResult._(isSuccess: false, isFailure: false, isCancelled: true, isPending: false);
  factory FawryPaymentResult.pending() => FawryPaymentResult._(isSuccess: false, isFailure: false, isCancelled: false, isPending: true);
}
