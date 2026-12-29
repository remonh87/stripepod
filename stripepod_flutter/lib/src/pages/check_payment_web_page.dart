import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/logic/payment_controller.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_button.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_card.dart';

/// Where Stripe sends the browser back to after a web payment: waits for the
/// webhook to settle the payment and shows how it ended.
class CheckPaymentWebPage extends StatefulWidget {
  const CheckPaymentWebPage({
    required this.paymentIntentId,
    required this.client,
    super.key,
  });

  final String paymentIntentId;
  final Client client;

  @override
  State<CheckPaymentWebPage> createState() => _CheckPaymentWebPageState();
}

class _CheckPaymentWebPageState extends State<CheckPaymentWebPage> {
  late final _controller = PaymentController(widget.client);

  @override
  void initState() {
    super.initState();
    _controller.checkPayment(widget.paymentIntentId);
  }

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
        final payment = _controller.payment;
        final error = _controller.error;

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
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 48, 24, 28),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: CheckoutCard(
                      padding: const EdgeInsets.all(40),
                      child: Column(
                        children: [
                          ...switch ((payment?.status, error)) {
                            (_, final Object error) => _result(
                              icon: Icons.error_outline,
                              iconColor: _failedColor,
                              circleColor: _failedTint,
                              title: 'Could not check your payment',
                              body: 'Reload this page to try again. $error',
                            ),
                            (null, _) => _result(
                              icon: null,
                              iconColor: accentColor,
                              circleColor: _accentTint,
                              title: 'Checking your payment…',
                              body:
                                  'Stripe sent you back here. We are waiting for '
                                  'Stripe to confirm the payment, which usually '
                                  'takes a few seconds.',
                            ),
                            (PaymentStatus.succeeded, _) => [
                              ..._result(
                                icon: Icons.check,
                                iconColor: Colors.white,
                                circleColor: successColor,
                                title: 'Payment succeeded',
                                body: 'Thanks. Stripe confirmed your payment.',
                              ),
                              const SizedBox(height: 28),
                              _Summary(payment: payment!),
                            ],
                            (PaymentStatus.pending, _) => _result(
                              icon: Icons.schedule,
                              iconColor: accentColor,
                              circleColor: _accentTint,
                              title: 'Payment still processing',
                              body:
                                  'Stripe has not confirmed the payment yet. '
                                  'Reload this page in a minute to check again.',
                            ),
                            (_, _) => [
                              ..._result(
                                icon: Icons.close,
                                iconColor: _failedColor,
                                circleColor: _failedTint,
                                title: 'Payment failed',
                                body:
                                    'Nothing was charged. Try again, or use '
                                    'another card.',
                              ),
                              const SizedBox(height: 28),
                              SizedBox(
                                width: double.infinity,
                                child: CheckoutButton(
                                  label: 'Try again',
                                  onPressed: () => context.go('/pay'),
                                ),
                              ),
                            ],
                          },
                          const SizedBox(height: 16),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: accentColor,
                              minimumSize: const Size(0, 48),
                              textStyle: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: () => context.go('/'),
                            child: const Text('Back to home'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The round icon, headline and explanation every outcome starts with.
  /// A null [icon] shows a spinner.
  List<Widget> _result({
    required IconData? icon,
    required Color iconColor,
    required Color circleColor,
    required String title,
    required String body,
  }) {
    return [
      Container(
        width: 72,
        height: 72,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: circleColor),
        child: icon == null
            ? SizedBox.square(
                dimension: 30,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: iconColor,
                ),
              )
            : Icon(icon, size: 36, color: iconColor),
      ),
      const SizedBox(height: 20),
      Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: inkColor,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        body,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, height: 1.5, color: mutedColor),
      ),
    ];
  }
}

const _accentTint = Color(0xFFEEEDFD);
const _failedColor = Color(0xFFB42318);
const _failedTint = Color(0xFFFDECEA);

class _Summary extends StatelessWidget {
  const _Summary({required this.payment});

  final Payment payment;

  @override
  Widget build(BuildContext context) {
    final amount =
        '${(payment.amount / 100).toStringAsFixed(2)} '
        '${payment.currency.toUpperCase()}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      decoration: BoxDecoration(
        color: groundColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          _row('Product', 'StripePod demo'),
          const Divider(height: 1, color: borderColor),
          _row('Amount', amount),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 15, color: mutedColor)),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: inkColor,
            ),
          ),
        ],
      ),
    );
  }
}
