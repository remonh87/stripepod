import 'package:flutter/material.dart';
import 'package:flutter_stripe_web/flutter_stripe_web.dart';

/// PaymentElement is an HtmlElementView, so Flutter scroll views never see
/// wheel or touch events over it. Capping it with `maxHeight` makes the
/// package give its host div native CSS overflow, which the browser scrolls.
/// A fixed `height` would not: the package clears that overflow every time
/// Stripe's content resizes, such as when a payment method expands.
class ScrollablePaymentElement extends StatelessWidget {
  const ScrollablePaymentElement({
    required this.clientSecret,
    super.key,
  });

  final String clientSecret;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Align(
          alignment: Alignment.topCenter,
          child: PaymentElement(
            autofocus: true,
            enablePostalCode: true,
            maxHeight: constraints.maxHeight,
            onCardChanged: (_) {},
            clientSecret: clientSecret,
          ),
        );
      },
    );
  }
}
