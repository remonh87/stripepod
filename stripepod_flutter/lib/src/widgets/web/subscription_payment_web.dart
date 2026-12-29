import 'package:flutter/material.dart';
import 'package:flutter_stripe_web/flutter_stripe_web.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_button.dart';
import 'package:stripepod_flutter/src/widgets/web/scrollable_payment_element.dart';

class SubscriptionPayment extends StatelessWidget {
  const SubscriptionPayment({
    required this.clientSecret,
    required this.returnPath,
    required this.onError,
    super.key,
  });

  final String clientSecret;

  /// Where Stripe sends the browser after the payment, relative to the app.
  final String returnPath;
  final void Function(Object error) onError;

  Future<void> _confirm() async {
    try {
      await WebStripe.instance.confirmPaymentElement(
        ConfirmPaymentElementOptions(
          confirmParams: ConfirmPaymentParams(
            return_url: Uri.base.resolve(returnPath).toString(),
          ),
        ),
      );
    } catch (e) {
      onError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: ScrollablePaymentElement(clientSecret: clientSecret)),
        const SizedBox(height: 16),
        CheckoutButton(label: 'Confirm payment', onPressed: _confirm),
      ],
    );
  }
}
