import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_button.dart';
import 'package:stripepod_flutter/src/widgets/checkout/payment_steps.dart';
import 'package:stripepod_flutter/src/widgets/checkout/product_card.dart';
import 'package:stripepod_flutter/src/widgets/checkout/total_row.dart';
import 'package:stripepod_flutter/src/logic/retry.dart';
import 'package:stripepod_flutter/src/wallet_config.dart';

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

  /// How many of [_steps] are behind us.
  int _done = 0;
  bool _loading = false;
  String _message = '';

  void pay() async {
    setState(() {
      _loading = true;
      _done = 0;
      _message = '';
    });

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
      final paymentInfo = await widget.client.pay.pay(1);
      if (mounted) setState(() => _done = 1);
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
      if (mounted) setState(() => _done = 2);

      final payment = await simpleRetry(
        action: () async {
          return widget.client.pay.getPaymentById(paymentInfo.paymentIntentId);
        },
        retryWhen: (payment) => payment.status == PaymentStatus.pending,
      );

      if (payment.status == PaymentStatus.succeeded) {
        _done = 3;
      } else {
        _message = 'Payment status: ${payment.status.name}';
      }
    } catch (e) {
      _done = 0;
      _message = 'Failed to pay: $e';
    }

    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final succeeded = _done == _steps.length;
    final label = switch (_done) {
      _ when !_loading => succeeded ? 'Pay again' : 'Pay \$100.00',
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
                    PaymentSteps(steps: _steps, done: _done),
                    if (succeeded) ...[
                      const SizedBox(height: 14),
                      const _Banner(
                        text: 'Payment succeeded',
                        icon: Icons.check_circle_outline,
                        background: Color(0xFFE2F5EA),
                        foreground: Color(0xFF0F6B42),
                      ),
                    ],
                    if (_message.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _Banner(
                        text: _message,
                        icon: Icons.error_outline,
                        background: const Color(0xFFFDECEA),
                        foreground: const Color(0xFFB42318),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              CheckoutButton(label: label, onPressed: _loading ? null : pay),
            ],
          ),
        ),
      ),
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
