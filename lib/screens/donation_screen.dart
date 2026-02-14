// lib/screens/donation_screen.dart
// Donation / Support screen: Paymob (card/wallet) and Fawry (online).
// Voluntary only; does not unlock any features or remove ads.

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';
import '../config/donation_config.dart';
import '../services/donation_service.dart';
import '../utils/error_handler.dart';

/// DonationScreen: optional support with Paymob or Fawry.
/// Wording: "Support Us", "Donate", "Optional" only (Play Store compliant).
class DonationScreen extends StatefulWidget {
  const DonationScreen({super.key});

  @override
  State<DonationScreen> createState() => _DonationScreenState();
}

class _DonationScreenState extends State<DonationScreen> {
  int? _selectedAmount;
  DonationGateway? _selectedGateway;
  bool _isLoading = false;
  bool _showPaymentWebView = false;
  String? _paymentUrl;
  DonationGateway? _currentGateway;
  WebViewController? _webViewController;

  final DonationService _donationService = DonationService();

  @override
  Widget build(BuildContext context) {
    final isArabic = LocaleHelper.isArabic;
    final theme = Theme.of(context);

    if (_showPaymentWebView && _paymentUrl != null) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.appBarTheme.backgroundColor,
          elevation: 0,
          title: Text(
            isArabic ? 'التبرع' : 'Donate',
            style: TextStyle(fontFamily: isArabic ? 'Amiri' : 'Inter'),
          ),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => _handlePaymentCancelled(),
          ),
        ),
        body: _buildWebView(),
      );
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.appBarTheme.backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isArabic ? 'اشتر لي قهوة' : 'Buy me a coffee',
          style: TextStyle(fontFamily: isArabic ? 'Amiri' : 'Inter'),
        ),
      ),
      body: _buildDonationContent(isArabic),
    );
  }

  Widget _buildDonationContent(bool isArabic) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header icon and message
          Center(
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: AppConstants.primaryGreen.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.favorite,
                    color: AppConstants.primaryGreen,
                    size: 48,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  isArabic ? 'دعمك يعني الكثير' : 'Support the Developer',
                  style: TextStyle(
                    fontFamily: isArabic ? 'Amiri' : 'Inter',
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppConstants.primaryGreen.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppConstants.primaryGreen.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    isArabic
                        ? 'دعمك يساعدنا على ابقاء التطبيق مجاني وخالي من الاعلانات.'
                        : 'Support the developer to keep the app free and ad-free.',
                    style: TextStyle(
                      fontFamily: isArabic ? 'Amiri' : 'Inter',
                      fontSize: 14,
                      height: 1.6,
                      color: AppConstants.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Donation amounts
          Text(
            isArabic ? 'اختر مبلغ الإكرامية' : 'Select Tip Amount',
            style: TextStyle(
              fontFamily: isArabic ? 'Amiri' : 'Inter',
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppConstants.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          _buildAmountGrid(isArabic),
          const SizedBox(height: 14),

          // Payment method: Paymob (Card / Wallet) and Fawry (Online)
          _buildPaymentMethodSection(isArabic),
          const SizedBox(height: 14),

          // Donate button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _canProceed() ? _handleDonate : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppConstants.primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                disabledBackgroundColor: AppConstants.primaryGreen.withValues(
                  alpha: 0.5,
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Text(
                      isArabic ? 'متابعة للدفع' : 'Proceed to Checkout',
                      style: TextStyle(
                        fontFamily: isArabic ? 'Amiri' : 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 14),

          // Security note
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppConstants.textSecondary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.lock_outline,
                  color: AppConstants.textSecondary,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isArabic
                        ? 'جميع المدفوعات آمنة ومشفرة'
                        : 'All payments are secure and encrypted',
                    style: TextStyle(
                      fontFamily: isArabic ? 'Amiri' : 'Inter',
                      fontSize: 12,
                      color: AppConstants.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _canProceed() {
    if (_selectedAmount == null || _isLoading) return false;
    final gateways = _donationService.enabledGateways;
    if (gateways.isEmpty) return false;
    if (gateways.length == 1) {
      final g = gateways.first;
      final soon =
          (g == DonationGateway.fawry && DonationConfig.fawryComingSoon) ||
          (g == DonationGateway.paymob && DonationConfig.paymobComingSoon);
      return !soon;
    }
    if (_selectedGateway == null) return false;
    if (_selectedGateway == DonationGateway.fawry &&
        DonationConfig.fawryComingSoon) {
      return false;
    }
    if (_selectedGateway == DonationGateway.paymob &&
        DonationConfig.paymobComingSoon) {
      return false;
    }
    return true;
  }

  Widget _buildPaymentMethodSection(bool isArabic) {
    final gateways = _donationService.enabledGateways;
    if (gateways.isEmpty) return const SizedBox.shrink();
    if (gateways.length == 1) {
      // Auto-select single gateway; optional: show label
      if (_selectedGateway != gateways.first) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _selectedGateway = gateways.first);
        });
      }
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isArabic ? 'طريقة الدفع' : 'Payment Method',
          style: TextStyle(
            fontFamily: isArabic ? 'Amiri' : 'Inter',
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppConstants.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        ...gateways.map((g) => _buildPaymentMethodTile(isArabic, g)),
      ],
    );
  }

  Widget _buildPaymentMethodTile(bool isArabic, DonationGateway gateway) {
    final isSoon =
        (gateway == DonationGateway.fawry && DonationConfig.fawryComingSoon) ||
        (gateway == DonationGateway.paymob && DonationConfig.paymobComingSoon);
    final isSelected = _selectedGateway == gateway && !isSoon;
    String label;
    String subtitle;
    IconData icon;
    if (gateway == DonationGateway.paymob) {
      label = isArabic ? 'بطاقة / محفظة (Paymob)' : 'Card / Wallet (Paymob)';
      subtitle = isArabic
          ? 'فيزا، ماستركارد، محافظ'
          : 'Visa, Mastercard, Wallets';
      icon = Icons.credit_card;
    } else {
      label = isArabic ? 'فوري أونلاين' : 'Fawry (Online)';
      subtitle = isArabic ? 'الدفع عبر فوري أونلاين' : 'Pay with Fawry online';
      icon = Icons.payment;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isSoon
              ? null
              : () => setState(() => _selectedGateway = gateway),
          borderRadius: BorderRadius.circular(12),
          child: Opacity(
            opacity: isSoon ? 0.7 : 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppConstants.primaryGreen.withValues(alpha: 0.2)
                    : Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? AppConstants.primaryGreen
                      : AppConstants.textSecondary.withValues(alpha: 0.3),
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    icon,
                    color: isSelected
                        ? AppConstants.primaryGreen
                        : AppConstants.textSecondary,
                    size: 24,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            fontFamily: isArabic ? 'Amiri' : 'Inter',
                            fontSize: 16,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: isSelected
                                ? AppConstants.primaryGreen
                                : AppConstants.textPrimary,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontFamily: isArabic ? 'Amiri' : 'Inter',
                            fontSize: 12,
                            color: AppConstants.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isSoon)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppConstants.secondaryGold.withValues(
                          alpha: 0.3,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isArabic ? 'قريباً' : 'Soon',
                        style: TextStyle(
                          fontFamily: isArabic ? 'Amiri' : 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppConstants.secondaryGold,
                        ),
                      ),
                    )
                  else if (isSelected)
                    const Icon(
                      Icons.check_circle,
                      color: AppConstants.primaryGreen,
                      size: 22,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAmountGrid(bool isArabic) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 2.5,
      ),
      itemCount: DonationConfig.amountsEgp.length,
      itemBuilder: (context, index) {
        final amount = DonationConfig.amountsEgp[index];
        final isSelected = _selectedAmount == amount;

        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedAmount = amount;
            });
          },
          child: Container(
            decoration: BoxDecoration(
              color: isSelected
                  ? AppConstants.primaryGreen.withValues(alpha: 0.2)
                  : Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected
                    ? AppConstants.primaryGreen
                    : AppConstants.textSecondary.withValues(alpha: 0.3),
                width: isSelected ? 2 : 1,
              ),
            ),
            child: Center(
              child: Text(
                '$amount ${isArabic ? 'جنيه' : 'EGP'}',
                style: TextStyle(
                  fontFamily: isArabic ? 'Amiri' : 'Inter',
                  fontSize: 16,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected
                      ? AppConstants.primaryGreen
                      : AppConstants.textPrimary,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildWebView() {
    if (_paymentUrl == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppConstants.primaryGreen),
      );
    }

    _webViewController ??= WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            ErrorHandler.logInfo('DonationScreen: Page started: $url');
          },
          onPageFinished: (String url) {
            ErrorHandler.logInfo('DonationScreen: Page finished: $url');
          },
          onWebResourceError: (WebResourceError error) {
            ErrorHandler.logError(
              'DonationScreen: WebView error',
              error: '${error.description} (${error.errorCode})',
            );
          },
          onNavigationRequest: (NavigationRequest request) {
            final url = request.url;
            ErrorHandler.logInfo('DonationScreen: Navigation to: $url');

            final gateway = _currentGateway;
            if (gateway == null) return NavigationDecision.navigate;

            // Parse callback using the gateway that started this checkout
            final result = _donationService.parseCallback(url, gateway);

            if (result.isSuccess) {
              _handlePaymentSuccess();
              return NavigationDecision.prevent;
            }
            if (result.isFailure) {
              _handlePaymentFailure(result.errorMessage ?? 'Payment failed');
              return NavigationDecision.prevent;
            }
            if (result.isCancelled) {
              _handlePaymentCancelled();
              return NavigationDecision.prevent;
            }
            // Paymob: intercept known callback/response paths
            if (url.contains('callback') || url.contains('response')) {
              if (result.isPending) return NavigationDecision.navigate;
              _handlePaymentCallback(url);
              return NavigationDecision.prevent;
            }
            if (url.contains('success=true') ||
                url.contains('txn_response_code=APPROVED')) {
              _handlePaymentSuccess();
              return NavigationDecision.prevent;
            }
            if (url.contains('success=false') || url.contains('error')) {
              _handlePaymentFailure('Payment was declined');
              return NavigationDecision.prevent;
            }

            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(_paymentUrl!));

    return WebViewWidget(controller: _webViewController!);
  }

  Future<void> _handleDonate() async {
    if (_selectedAmount == null) return;

    final gateways = _donationService.enabledGateways;
    final gateway = gateways.length == 1 ? gateways.first : _selectedGateway;
    if (gateway == null && gateways.length > 1) return;

    setState(() {
      _isLoading = true;
    });

    try {
      DonationCheckoutResult result;
      if (gateway == DonationGateway.paymob) {
        result = await _donationService.donateWithPaymob(_selectedAmount!);
      } else if (gateway == DonationGateway.fawry) {
        result = await _donationService.donateWithFawry(_selectedAmount!);
      } else {
        result = DonationCheckoutResult.failure(
          'Please select a payment method',
          DonationGateway.paymob,
        );
      }

      if (!result.isSuccess || result.checkoutUrl == null) {
        final msg = result.errorMessage ?? '';
        if (msg.toLowerCase() == 'soon') {
          _showSoonDialog();
        } else {
          _showErrorDialog(
            LocaleHelper.isArabic
                ? 'فشل في بدء عملية الدفع'
                : 'Failed to start payment process',
            result.errorMessage ??
                (LocaleHelper.isArabic
                    ? 'يرجى المحاولة مرة أخرى'
                    : 'Please try again'),
          );
        }
        setState(() => _isLoading = false);
        return;
      }

      setState(() {
        _isLoading = false;
        _paymentUrl = result.checkoutUrl;
        _currentGateway = result.gateway;
        _showPaymentWebView = true;
      });
      _webViewController = null;
    } catch (e) {
      ErrorHandler.logError(
        'DonationScreen: Error initiating payment',
        error: e,
      );
      setState(() => _isLoading = false);
      _showErrorDialog(
        LocaleHelper.isArabic ? 'حدث خطأ' : 'An error occurred',
        LocaleHelper.isArabic ? 'يرجى المحاولة مرة أخرى' : 'Please try again',
      );
    }
  }

  void _handlePaymentCallback(String url) {
    final gateway = _currentGateway;
    if (gateway == null) return;
    final result = _donationService.parseCallback(url, gateway);
    if (result.isSuccess) {
      _handlePaymentSuccess();
    } else if (result.isFailure) {
      _handlePaymentFailure(result.errorMessage ?? 'Payment failed');
    } else if (result.isCancelled) {
      _handlePaymentCancelled();
    }
  }

  void _handlePaymentSuccess() {
    Navigator.of(context).pop(); // Close WebView only; donation screen stays
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _buildThankYouDialog(
        onOk: () {
          Navigator.of(dialogContext).pop(); // Close dialog
          Navigator.of(
            context,
          ).pop(); // Close donation screen and return to Settings/Home
        },
      ),
    );
  }

  void _handlePaymentFailure(String message) {
    Navigator.of(context).pop(); // Close WebView

    _showErrorDialog(
      LocaleHelper.isArabic ? 'فشل الدفع' : 'Payment Failed',
      message,
    );
  }

  void _handlePaymentCancelled() {
    Navigator.of(context).pop(); // Close WebView
    setState(() {
      _showPaymentWebView = false;
      _paymentUrl = null;
      _webViewController = null;
    });
  }

  Widget _buildThankYouDialog({VoidCallback? onOk}) {
    final isArabic = LocaleHelper.isArabic;

    return AlertDialog(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      contentPadding: const EdgeInsets.all(24),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppConstants.success.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle,
              color: AppConstants.success,
              size: 48,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            isArabic ? 'شكراً لك!' : 'Thank You!',
            style: TextStyle(
              fontFamily: isArabic ? 'Amiri' : 'Inter',
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppConstants.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isArabic
                ? 'شكراً لدعمك! تبرعك يساعدنا على مواصلة تطوير التطبيق.'
                : 'Thank you for your support! Your donation helps us continue developing the app.',
            style: TextStyle(
              fontFamily: isArabic ? 'Amiri' : 'Inter',
              fontSize: 16,
              color: AppConstants.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: onOk ?? () => Navigator.of(context).pop(),
          child: Text(
            isArabic ? 'حسناً' : 'OK',
            style: TextStyle(
              fontFamily: isArabic ? 'Amiri' : 'Inter',
              color: AppConstants.primaryGreen,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  String _soonDialogMessage(bool isArabic) {
    final paymobSoon = DonationConfig.paymobComingSoon;
    final fawrySoon = DonationConfig.fawryComingSoon;
    if (paymobSoon && fawrySoon) {
      return isArabic
          ? 'خيارات التبرع ستكون متاحة قريباً.'
          : 'Donation payment options will be available soon.';
    }
    if (paymobSoon) {
      return isArabic
          ? 'الدفع عبر بطاقة/محفظة (Paymob) سيكون متاحاً قريباً. استخدم فوري أونلاين للتبرع الآن.'
          : 'Card / Wallet (Paymob) will be available soon. Use Fawry (Online) to donate now.';
    }
    return isArabic
        ? 'الدفع عبر فوري سيكون متاحاً قريباً. استخدم بطاقة أو محفظة (Paymob) للتبرع الآن.'
        : 'Fawry (Online) payment will be available soon. Use Card / Wallet (Paymob) to donate now.';
  }

  void _showSoonDialog() {
    final isArabic = LocaleHelper.isArabic;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(
              Icons.schedule,
              color: AppConstants.secondaryGold,
              size: 28,
            ),
            const SizedBox(width: 12),
            Text(
              isArabic ? 'قريباً' : 'Coming Soon',
              style: TextStyle(
                fontFamily: isArabic ? 'Amiri' : 'Inter',
                color: AppConstants.textPrimary,
              ),
            ),
          ],
        ),
        content: Text(
          _soonDialogMessage(isArabic),
          style: TextStyle(
            fontFamily: isArabic ? 'Amiri' : 'Inter',
            color: AppConstants.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              isArabic ? 'حسناً' : 'OK',
              style: TextStyle(
                fontFamily: isArabic ? 'Amiri' : 'Inter',
                color: AppConstants.primaryGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showErrorDialog(String title, String message) {
    final isArabic = LocaleHelper.isArabic;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: TextStyle(
            fontFamily: isArabic ? 'Amiri' : 'Inter',
            color: AppConstants.error,
          ),
        ),
        content: Text(
          message,
          style: TextStyle(
            fontFamily: isArabic ? 'Amiri' : 'Inter',
            color: AppConstants.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              isArabic ? 'حسناً' : 'OK',
              style: TextStyle(
                fontFamily: isArabic ? 'Amiri' : 'Inter',
                color: AppConstants.primaryGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
