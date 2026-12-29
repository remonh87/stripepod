import 'package:flutter/material.dart';
import 'package:flutter_stripe_web/flutter_stripe_web.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_button.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_card.dart';
import 'package:stripepod_flutter/src/widgets/checkout/payment_steps.dart';
import 'package:stripepod_flutter/src/widgets/checkout/product_card.dart';
import 'package:stripepod_flutter/src/widgets/checkout/total_row.dart';
import 'package:stripepod_flutter/src/widgets/web/scrollable_payment_element.dart';

class PayPageWebImpl extends StatefulWidget {
  const PayPageWebImpl({
    required this.client,
    super.key,
  });

  final Client client;

  @override
  State<PayPageWebImpl> createState() => _PayPageWebImplState();
}

class _PayPageWebImplState extends State<PayPageWebImpl> {
  static const _desktopBreakpoint = 600.0;
  static const _steps = [
    ('Payment started', 'Our server asks Stripe to set up the payment.'),
    ('Enter payment details', 'Fill in the form, or pick a wallet.'),
    ('Confirmed by Stripe', 'Stripe sends you back here and tells our server.'),
  ];

  String? _clientSecret;
  bool _loading = false;
  String _message = '';

  void pay() async {
    setState(() {
      _loading = true;
      _message = '';
    });
    try {
      final paymentInfo = await widget.client.pay.pay(1);
      _clientSecret = paymentInfo.clientSecret;
    } catch (e) {
      _message = 'Failed to pay: $e';
    }
    if (mounted) setState(() => _loading = false);
  }

  void _confirmPayment() async {
    await WebStripe.instance.confirmPaymentElement(
      ConfirmPaymentElementOptions(
        confirmParams: ConfirmPaymentParams(
          return_url: Uri.base.resolve('check-payment').toString(),
        ),
      ),
    );
  }

  Widget _button() {
    final clientSecret = _clientSecret;
    return CheckoutButton(
      label: clientSecret == null ? 'Continue to payment' : 'Pay \$100.00',
      onPressed: _loading
          ? null
          : clientSecret == null
          ? pay
          : _confirmPayment,
    );
  }

  Widget _paymentElementOrHint() {
    final clientSecret = _clientSecret;
    return clientSecret == null
        ? const Text(
            'Start the payment to fill in your card details.',
            style: TextStyle(fontSize: 15, color: mutedColor),
          )
        : ScrollablePaymentElement(clientSecret: clientSecret);
  }

  Widget _statusAndMessage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaymentSteps(steps: _steps, done: _clientSecret == null ? 0 : 1),
        if (_message.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(_message, style: const TextStyle(color: Color(0xFFB42318))),
        ],
      ],
    );
  }

  Widget _desktopLayout() {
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
              _statusAndMessage(),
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
                Expanded(child: _paymentElementOrHint()),
                const SizedBox(height: 18),
                _button(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _mobileLayout() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ProductCard(),
        const SizedBox(height: 14),
        const TotalRow(),
        const SizedBox(height: 16),
        Expanded(
          child: _clientSecret == null
              ? ListView(children: [_statusAndMessage()])
              : _paymentElementOrHint(),
        ),
        const SizedBox(height: 16),
        _button(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: groundColor,
      appBar: AppBar(
        backgroundColor: groundColor,
        foregroundColor: inkColor,
        centerTitle: true,
        title: const Text(
          'Checkout',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Padding(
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
                  child: isDesktop ? _desktopLayout() : _mobileLayout(),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
