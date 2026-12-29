import 'package:flutter/material.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/logic/payment_controller.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_button.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_card.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_scaffold.dart';
import 'package:stripepod_flutter/src/widgets/checkout/payment_steps.dart';
import 'package:stripepod_flutter/src/widgets/checkout/product_card.dart';
import 'package:stripepod_flutter/src/widgets/checkout/total_row.dart';

import '../widgets/web/payment_form_web.dart'
    if (dart.library.io) '../widgets/web/payment_form_stub.dart';

class PayPageWeb extends StatefulWidget {
  const PayPageWeb({
    required this.client,
    super.key,
  });

  final Client client;

  @override
  State<PayPageWeb> createState() => _PayPageWebState();
}

class _PayPageWebState extends State<PayPageWeb> {
  static const _desktopBreakpoint = 600.0;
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
              builder: (context, constraints) {
                final isDesktop = constraints.maxWidth >= _desktopBreakpoint;
                return Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: isDesktop
                        ? constraints.maxWidth.clamp(0, 1100)
                        : constraints.maxWidth.clamp(0, 800),
                    height: constraints.maxHeight,
                    child: isDesktop
                        ? _DesktopLayout(controller: _controller)
                        : _MobileLayout(controller: _controller),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _DesktopLayout extends StatelessWidget {
  const _DesktopLayout({required this.controller});

  final PaymentController controller;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 2,
          child: ListView(
            children: [
              const ProductCard(),
              const SizedBox(height: 14),
              const TotalRow(),
              const SizedBox(height: 22),
              _Progress(controller: controller),
            ],
          ),
        ),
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
    );
  }
}

class _MobileLayout extends StatelessWidget {
  const _MobileLayout({required this.controller});

  final PaymentController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ProductCard(),
        const SizedBox(height: 14),
        const TotalRow(),
        const SizedBox(height: 16),
        Expanded(
          child: _StartOrPay(
            controller: controller,
            beforeStart: ListView(
              children: [_Progress(controller: controller)],
            ),
          ),
        ),
        if (controller.clientSecret != null)
          _ErrorMessage(message: controller.message),
      ],
    );
  }
}

/// The start button with [beforeStart] above it and, once the payment has
/// started, Stripe's payment form.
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: beforeStart),
        const SizedBox(height: 16),
        CheckoutButton(
          label: 'Continue to payment',
          onPressed: controller.loading ? null : controller.startPayment,
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.controller});

  final PaymentController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaymentSteps(
          steps: const [
            (
              'Payment started',
              'Our server asks Stripe to set up the payment.',
            ),
            ('Enter payment details', 'Fill in the form, or pick a wallet.'),
            (
              'Confirmed by Stripe',
              'Stripe sends you back here and tells our server.',
            ),
          ],
          done: controller.clientSecret == null ? 0 : 1,
        ),
        _ErrorMessage(message: controller.message),
      ],
    );
  }
}

class _ErrorMessage extends StatelessWidget {
  const _ErrorMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    if (message.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Text(message, style: const TextStyle(color: dangerColor)),
    );
  }
}
