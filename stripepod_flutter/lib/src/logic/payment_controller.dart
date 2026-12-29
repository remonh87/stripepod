import 'package:flutter/foundation.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/logic/retry.dart';
import 'package:stripepod_flutter/src/wallet_config.dart';

/// The one-time payment. Mobile pays in one go with [payWithPaymentSheet].
/// The web takes two pages, because Stripe redirects the browser: the pay page
/// calls [startPayment] and the page Stripe sends the browser back to calls
/// [checkPayment].
class PaymentController extends ChangeNotifier {
  PaymentController(this._client);

  final Client _client;

  /// Mobile: how many of the three payment steps are behind us.
  int stepsDone = 0;
  bool loading = false;
  String message = '';

  /// Web: set by [startPayment], for the Payment Element.
  String? clientSecret;

  /// Web: how the payment ended, set by [checkPayment].
  Payment? payment;

  /// Web: why [checkPayment] could not find out how the payment ended.
  Object? error;

  bool _disposed = false;

  Future<void> payWithPaymentSheet() async {
    loading = true;
    stepsDone = 0;
    message = '';
    notifyListeners();

    // normally you would request them in the app checkout screen
    final billingDetails = BillingDetails(
      name: 'My company',
      email: 'email@mycompany.com',
      phone: '+48888000888',
      address: Address(
        city: 'Houston',
        country: 'US',
        line1: '1459  Circle Drive',
        line2: '',
        state: 'Texas',
        postalCode: '77063',
      ),
    );

    try {
      final paymentInfo = await _client.pay.pay(1);
      stepsDone = 1;
      notifyListeners();
      const countryCode = merchantCountryCode;
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: paymentInfo.clientSecret,
          billingDetails: billingDetails,
          merchantDisplayName: merchantDisplayName,
          // flutter_stripe refuses to open the sheet, cards included, when it
          // gets an Apple Pay config without a merchant identifier.
          applePay: countryCode == null || appleMerchantIdentifier == null
              ? null
              : PaymentSheetApplePay(merchantCountryCode: countryCode),
          googlePay: countryCode == null
              ? null
              : PaymentSheetGooglePay(
                  merchantCountryCode: countryCode,
                  testEnv: !livemode,
                ),
        ),
      );

      await Stripe.instance.presentPaymentSheet();
      stepsDone = 2;
      notifyListeners();

      final settled = await _waitForWebhook(paymentInfo.paymentIntentId);

      if (settled.status == PaymentStatus.succeeded) {
        stepsDone = 3;
      } else {
        message = 'Payment status: ${settled.status.name}';
      }
    } catch (e) {
      stepsDone = 0;
      message = 'Failed to pay: $e';
    }

    loading = false;
    notifyListeners();
  }

  Future<void> startPayment() async {
    loading = true;
    message = '';
    notifyListeners();
    try {
      final paymentInfo = await _client.pay.pay(1);
      clientSecret = paymentInfo.clientSecret;
    } catch (e) {
      message = 'Failed to pay: $e';
    }
    loading = false;
    notifyListeners();
  }

  /// Web: the Payment Element could not confirm the payment.
  void paymentFailed(Object error) {
    message = 'Failed to pay: $error';
    notifyListeners();
  }

  Future<void> checkPayment(String paymentIntentId) async {
    try {
      payment = await _waitForWebhook(paymentIntentId);
    } catch (e) {
      error = e;
    }
    notifyListeners();
  }

  // The webhook settles the payment, usually within seconds.
  Future<Payment> _waitForWebhook(String paymentIntentId) {
    return simpleRetry(
      action: () => _client.pay.getPaymentById(paymentIntentId),
      retryWhen: (payment) => payment.status == PaymentStatus.pending,
    );
  }

  // The page can close while a payment is still waiting for Stripe.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
