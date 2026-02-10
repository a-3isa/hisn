// lib/services/paymob_service.dart
// Paymob Accept API integration for donations (card / wallet).
//
// Security: API keys must not be hardcoded. In production, move
// authentication, order creation, and payment key request to your backend.

import 'dart:convert';
import 'package:http/http.dart' as http;
import '../utils/error_handler.dart';
import '../config/donation_config.dart';

/// Paymob flow: 1) Authenticate → auth_token
/// 2) Create order → order_id
/// 3) Request payment key → payment_key
/// 4) Open iframe URL in WebView; listen for redirect/callback.
class PaymobService {
  static const String _baseUrl = 'https://accept.paymob.com/api';
  static const String _authEndpoint = '/auth/tokens';
  static const String _orderEndpoint = '/ecommerce/orders';
  static const String _paymentKeyEndpoint = '/acceptance/payment_keys';

  // TODO: Move to backend. Replace with your Paymob API key and integration ID.
  static const String _apiKey = 'YOUR_PAYMOB_API_KEY';
  static const int _integrationId = 0; // Your card integration ID
  static const int _iframeId = 0; // Your iframe ID

  /// Step 1: Authenticate with Paymob.
  Future<String?> _authenticate() async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl$_authEndpoint'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'api_key': _apiKey}),
      );
      if (response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['token'] as String?;
      }
      ErrorHandler.logError(
        'PaymobService: auth failed',
        error: '${response.statusCode} ${response.body}',
      );
      return null;
    } catch (e) {
      ErrorHandler.logError('PaymobService: auth error', error: e);
      return null;
    }
  }

  /// Step 2: Create order with donation amount.
  Future<int?> _createOrder(String authToken, int amountCents) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl$_orderEndpoint'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'auth_token': authToken,
          'delivery_needed': false,
          'amount_cents': amountCents,
          'currency': DonationConfig.currency,
          'items': [
            {
              'name': 'Donation to Hisn App',
              'amount_cents': amountCents,
              'description':
                  'Voluntary donation to support the development team',
              'quantity': 1,
            },
          ],
        }),
      );
      if (response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['id'] as int?;
      }
      ErrorHandler.logError(
        'PaymobService: order failed',
        error: '${response.statusCode} ${response.body}',
      );
      return null;
    } catch (e) {
      ErrorHandler.logError('PaymobService: order error', error: e);
      return null;
    }
  }

  /// Step 3: Request payment key for iframe.
  Future<String?> _requestPaymentKey({
    required String authToken,
    required int orderId,
    required int amountCents,
    required String billingDataJson,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl$_paymentKeyEndpoint'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'auth_token': authToken,
          'amount_cents': amountCents,
          'expiration': 3600,
          'order_id': orderId,
          'billing_data': jsonDecode(billingDataJson),
          'currency': DonationConfig.currency,
          'integration_id': _integrationId,
        }),
      );
      if (response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['token'] as String?;
      }
      ErrorHandler.logError(
        'PaymobService: payment key failed',
        error: '${response.statusCode} ${response.body}',
      );
      return null;
    } catch (e) {
      ErrorHandler.logError('PaymobService: payment key error', error: e);
      return null;
    }
  }

  /// Returns the payment iframe URL for WebView. Used by DonationService.
  String getPaymentIframeUrl(String paymentKey) {
    return 'https://accept.paymob.com/api/acceptance/iframes/$_iframeId?payment_key=$paymentKey';
  }

  /// Parses redirect/callback URL from WebView to detect success/failure.
  PaymentResult parsePaymentResult(String url) {
    try {
      final uri = Uri.parse(url);
      if (uri.queryParameters['success'] == 'true') {
        return PaymentResult.success();
      }
      if (uri.queryParameters['success'] == 'false') {
        return PaymentResult.failure(
          uri.queryParameters['message'] ?? 'Payment failed',
        );
      }
      if (uri.queryParameters['txn_response_code'] == 'APPROVED') {
        return PaymentResult.success();
      }
      return PaymentResult.pending();
    } catch (e) {
      ErrorHandler.logError('PaymobService: parse result', error: e);
      return PaymentResult.failure('Unable to process payment result');
    }
  }

  /// Full flow: auth → order → payment key. Returns checkout URL for WebView.
  /// In production, replace with a single call to your backend that returns the URL.
  Future<PaymobCheckoutResult> getCheckoutUrl({
    required int amountEgp,
    required String billingDataJson,
  }) async {
    final amountCents = amountEgp * 100;
    final authToken = await _authenticate();
    if (authToken == null) {
      return PaymobCheckoutResult.failure('Authentication failed');
    }

    final orderId = await _createOrder(authToken, amountCents);
    if (orderId == null) {
      return PaymobCheckoutResult.failure('Order creation failed');
    }

    final paymentKey = await _requestPaymentKey(
      authToken: authToken,
      orderId: orderId,
      amountCents: amountCents,
      billingDataJson: billingDataJson,
    );
    if (paymentKey == null) {
      return PaymobCheckoutResult.failure('Payment key request failed');
    }

    return PaymobCheckoutResult.success(getPaymentIframeUrl(paymentKey));
  }
}

class PaymentResult {
  final bool isSuccess;
  final bool isFailure;
  final bool isPending;
  final String? errorMessage;

  PaymentResult({
    required this.isSuccess,
    required this.isFailure,
    required this.isPending,
    this.errorMessage,
  });

  factory PaymentResult.success() =>
      PaymentResult(isSuccess: true, isFailure: false, isPending: false);
  factory PaymentResult.failure(String message) => PaymentResult(
    isSuccess: false,
    isFailure: true,
    isPending: false,
    errorMessage: message,
  );
  factory PaymentResult.pending() =>
      PaymentResult(isSuccess: false, isFailure: false, isPending: true);
}

class PaymobCheckoutResult {
  final bool isSuccess;
  final String? checkoutUrl;
  final String? errorMessage;

  PaymobCheckoutResult._({
    required this.isSuccess,
    this.checkoutUrl,
    this.errorMessage,
  });
  factory PaymobCheckoutResult.success(String url) =>
      PaymobCheckoutResult._(isSuccess: true, checkoutUrl: url);
  factory PaymobCheckoutResult.failure(String error) =>
      PaymobCheckoutResult._(isSuccess: false, errorMessage: error);
}
