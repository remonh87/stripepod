import 'package:flutter/material.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/logic/payment_controller.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_button.dart';
import 'package:stripepod_flutter/src/widgets/checkout/payment_steps.dart';
import 'package:stripepod_flutter/src/widgets/checkout/product_card.dart';
import 'package:stripepod_flutter/src/widgets/checkout/total_row.dart';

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
  static const _steps = [
    ('Payment started', 'Our server asks Stripe to set up the payment.'),
    ('Payment sheet open', 'Enter a card or pick Apple Pay or Google Pay.'),
    ('Confirmed by Stripe', 'Stripe tells our server the money came in.'),
  ];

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
        final succeeded = _controller.stepsDone == _steps.length;
        final label = switch (_controller.stepsDone) {
          _ when !_controller.loading =>
            succeeded ? 'Pay again' : 'Pay \$100.00',
          0 => 'Starting payment…',
          1 => 'Opening payment sheet…',
          _ => 'Waiting for Stripe…',
        };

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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ListView(
                      children: [
                        const ProductCard(),
                        const SizedBox(height: 14),
                        const TotalRow(),
                        const SizedBox(height: 22),
                        PaymentSteps(
                          steps: _steps,
                          done: _controller.stepsDone,
                        ),
                        if (succeeded) ...[
                          const SizedBox(height: 14),
                          const _Banner(
                            text: 'Payment succeeded',
                            icon: Icons.check_circle_outline,
                            background: Color(0xFFE2F5EA),
                            foreground: Color(0xFF0F6B42),
                          ),
                        ],
                        if (_controller.message.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _Banner(
                            text: _controller.message,
                            icon: Icons.error_outline,
                            background: const Color(0xFFFDECEA),
                            foreground: const Color(0xFFB42318),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  CheckoutButton(
                    label: label,
                    onPressed: _controller.loading
                        ? null
                        : _controller.payWithPaymentSheet,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.text,
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final String text;
  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: foreground),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
