import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/retry.dart';
import 'package:stripepod_flutter/src/ui/app_colors.dart';
import 'package:stripepod_flutter/src/ui/checkout_parts.dart';
import 'package:stripepod_flutter/src/wallet_config.dart';

import 'platforms/subscription_payment_web.dart'
    if (dart.library.io) 'platforms/subscription_payment_stub.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({
    required this.client,
    this.redirectStatus,
    super.key,
  });

  final Client client;

  /// Set by Stripe when the web payment redirects back to this screen.
  final String? redirectStatus;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  Subscription? _subscription;
  List<SubscriptionPlan> _plans = [];
  String _message = '';
  bool _loading = true;
  String? _clientSecret;
  String? _selectedPriceId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      if (widget.redirectStatus == 'succeeded') {
        await _awaitActivation();
      } else {
        _subscription = await widget.client.subscription.getSubscription();
        _plans = await widget.client.subscription.listPlans();
        if (widget.redirectStatus == 'failed') _message = 'Payment failed';
      }
    } catch (e) {
      _message = 'Failed to load the subscription: $e';
    }
    if (mounted) setState(() => _loading = false);
  }

  // The webhook activates the subscription, usually within seconds.
  Future<void> _awaitActivation() async {
    _subscription = await simpleRetry(
      action: widget.client.subscription.getSubscription,
      retryWhen: (subscription) => subscription?.status == 'incomplete',
    );
  }

  Future<void> _subscribe(String priceId) async {
    setState(() {
      _loading = true;
      _message = '';
    });

    try {
      final clientSecret = await widget.client.subscription.subscribe(
        priceId,
      );
      if (kIsWeb) {
        if (mounted) {
          setState(() {
            _clientSecret = clientSecret;
            _loading = false;
          });
        }
        return;
      }
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: clientSecret,
          merchantDisplayName: merchantDisplayName,
        ),
      );
      await Stripe.instance.presentPaymentSheet();
      await _awaitActivation();
    } on StripeException catch (e) {
      // Closing the payment sheet is not a failure.
      if (e.error.code != FailureCode.Canceled) {
        _message = 'Failed to subscribe: $e';
      }
    } catch (e) {
      _message = 'Failed to subscribe: $e';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final status = _subscription?.status;
    final clientSecret = _clientSecret;
    final subscribed = status == 'active' || status == 'past_due';

    final Widget content;
    if (_loading) {
      content = const Center(child: CircularProgressIndicator());
    } else if (clientSecret != null) {
      content = SubscriptionPayment(
        clientSecret: clientSecret,
        onError: (error) => setState(() => _message = 'Failed to pay: $error'),
      );
    } else if (subscribed) {
      content = ListView(children: [_overview(_subscription!)]);
    } else {
      content = _planPicker();
    }

    return Scaffold(
      backgroundColor: groundColor,
      appBar: AppBar(
        backgroundColor: groundColor,
        foregroundColor: inkColor,
        centerTitle: true,
        title: const Text(
          'Subscription',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: content),
                  if (_message.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      _message,
                      style: const TextStyle(color: Color(0xFFB42318)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _overview(Subscription subscription) {
    final active = subscription.status == 'active';
    final periodEnd = subscription.currentPeriodEnd?.toLocal();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: inkColor,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'YOUR SUBSCRIPTION',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: Color(0xFFA9AECB),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                active ? 'Active' : 'Payment due',
                style: TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1,
                  color: active
                      ? const Color(0xFF7CEBB3)
                      : const Color(0xFFFFC98A),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                active
                    ? 'Your subscription renews automatically.'
                    : 'Your last payment did not go through.',
                style: const TextStyle(fontSize: 15, color: Color(0xFFD7DAEA)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        CheckoutCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(
            children: [
              if (periodEnd != null)
                _detail(
                  active ? 'Renews on' : 'Period ends on',
                  _date(periodEnd),
                ),
              if (periodEnd != null) const Divider(height: 1),
              _detail('Member since', _date(subscription.createdAt.toLocal())),
            ],
          ),
        ),
      ],
    );
  }

  Widget _detail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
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

  Widget _planPicker() {
    // The most expensive plan is the highest tier.
    final plans = [..._plans]
      ..sort((a, b) => a.unitAmount.compareTo(b.unitAmount));
    final selected = plans
        .where((plan) => plan.priceId == _selectedPriceId)
        .firstOrNull;
    final selectedPlan = selected ?? plans.firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            children: [
              const Text(
                'Choose a plan',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                  color: inkColor,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Billed through Stripe. Cancel any time.',
                style: TextStyle(fontSize: 15, color: mutedColor),
              ),
              const SizedBox(height: 24),
              if (plans.isEmpty)
                const Text(
                  'No plans found in Stripe',
                  style: TextStyle(color: mutedColor),
                ),
              for (final (tier, plan) in plans.indexed) ...[
                _PlanCard(
                  plan: plan,
                  tier: tier,
                  tiers: plans.length,
                  selected: plan == selectedPlan,
                  onTap: () => setState(() => _selectedPriceId = plan.priceId),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
        if (selectedPlan != null) ...[
          const SizedBox(height: 16),
          CheckoutButton(
            label: 'Subscribe to ${selectedPlan.name}',
            onPressed: () => _subscribe(selectedPlan.priceId),
          ),
        ],
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.tier,
    required this.tiers,
    required this.selected,
    required this.onTap,
  });

  final SubscriptionPlan plan;

  /// Zero-based position among [tiers] plans, cheapest first.
  final int tier;
  final int tiers;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFF7F7FE) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          width: 2,
          color: selected ? accentColor : borderColor,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (tiers > 1) ...[
                      Row(
                        children: [
                          for (var i = 0; i < tiers; i++)
                            Container(
                              width: 22,
                              height: 6,
                              margin: const EdgeInsets.only(right: 4),
                              decoration: BoxDecoration(
                                color: i <= tier ? accentColor : borderColor,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: Text(
                            plan.name,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              color: inkColor,
                            ),
                          ),
                        ),
                        if (tiers > 1 && tier == tiers - 1) ...[
                          const SizedBox(width: 8),
                          const Text(
                            'Highest tier',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: accentColor,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatPrice(plan),
                      style: const TextStyle(fontSize: 15, color: mutedColor),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? accentColor : const Color(0xFFC9CDDA),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _date(DateTime date) => date.toIso8601String().substring(0, 10);

String _formatPrice(SubscriptionPlan plan) {
  final amount =
      '${(plan.unitAmount / 100).toStringAsFixed(2)} ${plan.currency.toUpperCase()}';
  return plan.intervalCount == 1
      ? '$amount per ${plan.interval}'
      : '$amount every ${plan.intervalCount} ${plan.interval}s';
}
