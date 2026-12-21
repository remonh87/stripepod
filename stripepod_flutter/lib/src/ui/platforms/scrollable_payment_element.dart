import 'package:flutter/material.dart';
import 'package:flutter_stripe_web/flutter_stripe_web.dart';
import 'package:web/web.dart' as web;

class ScrollablePaymentElement extends StatefulWidget {
  const ScrollablePaymentElement({
    required this.clientSecret,
    super.key,
  });

  final String clientSecret;

  @override
  State<ScrollablePaymentElement> createState() =>
      _ScrollablePaymentElementState();
}

class _ScrollablePaymentElementState extends State<ScrollablePaymentElement> {
  double? _paymentElementHeight;

  /// PaymentElement is an HtmlElementView; Flutter scroll views never see
  /// wheel/touch events over it. Cap the host div and use native CSS overflow
  /// so the browser can scroll-chain from Stripe's iframe into that div.
  Future<void> _enableNativePaymentElementScroll(double maxHeight) async {
    final heightCss = '${maxHeight}px';
    for (var i = 0; i < 120; i++) {
      final el = web.document.getElementById('payment-element');
      if (el != null) {
        final htmlEl = el as web.HTMLElement;
        htmlEl.style
          ..height = heightCss
          ..minHeight = heightCss
          ..maxHeight = heightCss
          ..overflowY = 'auto';
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
  }

  void _scheduleNativeScroll(double height) {
    if (_paymentElementHeight == height) {
      return;
    }
    _paymentElementHeight = height;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _enableNativePaymentElementScroll(height);
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        _scheduleNativeScroll(height);
        return SizedBox(
          height: height,
          width: double.infinity,
          child: PaymentElement(
            autofocus: true,
            enablePostalCode: true,
            height: height,
            onCardChanged: (_) {},
            clientSecret: widget.clientSecret,
          ),
        );
      },
    );
  }
}
