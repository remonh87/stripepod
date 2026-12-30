import 'package:flutter/foundation.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/logic/retry.dart';
import 'package:stripepod_flutter/src/wallet_config.dart';

class SubscriptionController extends ChangeNotifier {
  SubscriptionController(this._client);

  final Client _client;

  Subscription? subscription;
  List<SubscriptionPlan> plans = [];
  String message = '';
  bool loading = true;

  /// Web: the payment to confirm with the Payment Element, which sends the
  /// browser back to [returnPath].
  String? clientSecret;
  String returnPath = 'subscription';

  String? selectedPriceId;
  bool choosingUpgrade = false;
  String? cardLast4;

  bool _disposed = false;

  /// [redirectStatus] is set by Stripe when the web payment redirects back to
  /// the app. [upgradeTo] is the price of the upgrade that payment was for, if
  /// it was one.
  Future<void> load({String? redirectStatus, String? upgradeTo}) async {
    try {
      if (redirectStatus == 'succeeded') {
        subscription = await _awaitWebhook(
          upgradeTo == null
              ? (subscription) => subscription?.status != 'incomplete'
              : (subscription) => subscription?.stripePriceId == upgradeTo,
        );
      } else {
        subscription = await _client.subscription.getSubscription();
        if (redirectStatus == 'failed') message = 'Payment failed';
      }
      plans = await _client.subscription.listPlans();
    } catch (e) {
      message = 'Failed to load the subscription: $e';
    }
    loading = false;
    notifyListeners();
  }

  // The webhook updates the subscription, usually within seconds.
  Future<Subscription?> _awaitWebhook(
    bool Function(Subscription? subscription) done,
  ) {
    return simpleRetry(
      action: _client.subscription.getSubscription,
      retryWhen: (subscription) => !done(subscription),
    );
  }

  Future<void> subscribe(String priceId) => _pay(
    () => _client.subscription.subscribe(priceId),
    failure: 'Failed to subscribe',
    returnPath: 'subscription',
    done: (subscription) => subscription?.status != 'incomplete',
  );

  Future<void> upgrade(String priceId) => _pay(
    () => _client.subscription.upgrade(priceId),
    failure: 'Failed to upgrade',
    returnPath: 'subscription?upgrade_to=$priceId',
    done: (subscription) => subscription?.stripePriceId == priceId,
  );

  /// Runs [start] and, when it returns a client secret, confirms that payment
  /// with the payment sheet. On web it hands the secret and [returnPath] to
  /// the page instead, for the Payment Element. Then waits until the stored
  /// subscription is [done].
  Future<void> _pay(
    Future<String?> Function() start, {
    required String failure,
    required String returnPath,
    required bool Function(Subscription? subscription) done,
  }) async {
    loading = true;
    message = '';
    notifyListeners();

    try {
      final clientSecret = await start();
      if (clientSecret != null && kIsWeb) {
        this.clientSecret = clientSecret;
        this.returnPath = returnPath;
        loading = false;
        notifyListeners();
        return;
      }
      if (clientSecret != null) {
        await Stripe.instance.initPaymentSheet(
          paymentSheetParameters: SetupPaymentSheetParameters(
            paymentIntentClientSecret: clientSecret,
            merchantDisplayName: merchantDisplayName,
          ),
        );
        await Stripe.instance.presentPaymentSheet();
      }
      subscription = await _awaitWebhook(done);
    } on StripeException catch (e) {
      // Closing the payment sheet is not a failure.
      if (e.error.code != FailureCode.Canceled) message = '$failure: $e';
    } catch (e) {
      message = '$failure: $e';
    }
    choosingUpgrade = false;
    loading = false;
    notifyListeners();
  }

  /// Web: the Payment Element could not confirm the payment.
  void paymentFailed(Object error) {
    message = 'Failed to pay: $error';
    notifyListeners();
  }

  Future<void> cancel() async {
    loading = true;
    message = '';
    notifyListeners();
    try {
      subscription = await _client.subscription.cancel();
    } catch (e) {
      message = 'Failed to cancel: $e';
    }
    loading = false;
    notifyListeners();
  }

  void selectPlan(String priceId) {
    selectedPriceId = priceId;
    notifyListeners();
  }

  void openUpgradePicker(String priceId) {
    selectedPriceId = priceId;
    choosingUpgrade = true;
    notifyListeners();
    _loadCard();
  }

  void closeUpgradePicker() {
    choosingUpgrade = false;
    notifyListeners();
  }

  Future<void> _loadCard() async {
    try {
      cardLast4 = await _client.subscription.getCardLast4();
      notifyListeners();
    } catch (_) {
      // Only the card is left out; the upgrade itself still works.
    }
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
