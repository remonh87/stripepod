import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/logic/payment_controller.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_button.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_card.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_scaffold.dart';
import 'package:stripepod_flutter/src/widgets/checkout/message_banner.dart';
import 'package:stripepod_flutter/src/widgets/checkout/payment_steps.dart';
import 'package:stripepod_flutter/src/widgets/checkout/product_card.dart';
import 'package:stripepod_flutter/src/widgets/checkout/total_row.dart';

import '../widgets/web/payment_form_web.dart'
    if (dart.library.io) '../widgets/web/payment_form_stub.dart';

const _steps = kIsWeb
    ? [
        ('Payment started', 'Our server asks Stripe to set up the payment.'),
        ('Enter payment details', 'Fill in the form, or pick a wallet.'),
        (
          'Confirmed by Stripe',
          'Stripe sends you back here and tells our server.',
        ),
      ]
    : [
        ('Payment started', 'Our server asks Stripe to set up the payment.'),
        ('Payment sheet open', 'Enter a card or pick Apple Pay or Google Pay.'),
        ('Confirmed by Stripe', 'Stripe tells our server the money came in.'),
      ];

class PayPage extends StatefulWidget {
  const PayPage({
    required this.client,
    super.key,
  });

  final Client client;

  @override
  State<PayPage> createState() => _PayPageState();
}

class _PayPageState extends State<PayPage> {
  late final _controller = PaymentController(widget.client);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return CheckoutScaffold(
          title: 'Checkout',
          body: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
            child: LayoutBuilder(
              // Mobile pays in a sheet, so it has nothing for a second column.
              builder: (context, constraints) =>
                  kIsWeb && constraints.maxWidth >= 600
                  ? _TwoColumns(controller: _controller)
                  : _OneColumn(controller: _controller),
            ),
          ),
        );
      },
    );
  }
}

class _OneColumn extends StatelessWidget {
  const _OneColumn({required this.controller});

  final PaymentController controller;

  @override
  Widget build(BuildContext context) {
    final paying = controller.clientSecret != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (paying) ...const [
          ProductCard(),
          SizedBox(height: 14),
          TotalRow(),
          SizedBox(height: 16),
        ],
        Expanded(
          child: _StartOrPay(
            controller: controller,
            beforeStart: _OrderAndProgress(controller: controller),
          ),
        ),
        if (paying) _ErrorBanner(message: controller.message),
      ],
    );
  }
}

class _TwoColumns extends StatelessWidget {
  const _TwoColumns({required this.controller});

  final PaymentController controller;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 2, child: _OrderAndProgress(controller: controller)),
            const SizedBox(width: 24),
            Expanded(
              flex: 3,
              child: CheckoutCard(
                padding: const EdgeInsets.all(28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Payment details',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: inkColor,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Expanded(
                      child: _StartOrPay(
                        controller: controller,
                        beforeStart: const Text(
                          'Start the payment to fill in your card details.',
                          style: TextStyle(fontSize: 15, color: mutedColor),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The pay button with [beforeStart] above it. On the web Stripe's payment
/// form replaces both once the payment has started.
class _StartOrPay extends StatelessWidget {
  const _StartOrPay({required this.controller, required this.beforeStart});

  final PaymentController controller;
  final Widget beforeStart;

  @override
  Widget build(BuildContext context) {
    final clientSecret = controller.clientSecret;
    if (clientSecret != null) {
      return PaymentForm(
        clientSecret: clientSecret,
        returnPath: 'check-payment',
        label: 'Pay \$100.00',
        onError: controller.paymentFailed,
      );
    }

    final label = switch (controller.stepsDone) {
      3 => 'Pay again',
      _ when !controller.loading =>
        kIsWeb ? 'Continue to payment' : 'Pay \$100.00',
      0 => 'Starting payment…',
      1 => 'Opening payment sheet…',
      _ => 'Waiting for Stripe…',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: beforeStart),
        const SizedBox(height: 16),
        CheckoutButton(
          label: label,
          onPressed: controller.loading ? null : controller.pay,
        ),
      ],
    );
  }
}

class _OrderAndProgress extends StatelessWidget {
  const _OrderAndProgress({required this.controller});

  final PaymentController controller;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        const ProductCard(),
        const SizedBox(height: 14),
        const TotalRow(),
        const SizedBox(height: 22),
        PaymentSteps(steps: _steps, done: controller.stepsDone),
        if (controller.stepsDone == _steps.length) ...const [
          SizedBox(height: 14),
          MessageBanner(
            text: 'Payment succeeded',
            icon: Icons.check_circle_outline,
            background: successTint,
            foreground: successInk,
          ),
        ],
        _ErrorBanner(message: controller.message),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    if (message.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: MessageBanner(
        text: message,
        icon: Icons.error_outline,
        background: dangerTint,
        foreground: dangerColor,
      ),
    );
  }
}
