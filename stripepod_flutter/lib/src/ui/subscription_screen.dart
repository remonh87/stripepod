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

  Future<void> _cancel(SubscriptionPlan? plan) async {
    final periodEnd = _subscription?.currentPeriodEnd?.toLocal();
    final confirmed = MediaQuery.sizeOf(context).width >= 600
        ? await showDialog<bool>(
            context: context,
            builder: (context) => Dialog(
              backgroundColor: Colors.white,
              insetPadding: const EdgeInsets.all(24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: _CancelConfirmation(
                  plan: plan,
                  periodEnd: periodEnd,
                  wide: true,
                ),
              ),
            ),
          )
        : await showModalBottomSheet<bool>(
            context: context,
            backgroundColor: Colors.white,
            showDragHandle: true,
            isScrollControlled: true,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            builder: (context) => SafeArea(
              child: _CancelConfirmation(
                plan: plan,
                periodEnd: periodEnd,
                wide: false,
              ),
            ),
          );
    if (confirmed != true) return;

    setState(() {
      _loading = true;
      _message = '';
    });
    try {
      _subscription = await widget.client.subscription.cancel();
    } catch (e) {
      _message = 'Failed to cancel: $e';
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
                      style: const TextStyle(color: _dangerColor),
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
    final cancelling = subscription.cancelAtPeriodEnd;
    final periodEnd = subscription.currentPeriodEnd?.toLocal();
    final plans = _sortedPlans;
    // Null for rows stored before the price was, and for a price no longer listed.
    final plan = plans
        .where((plan) => plan.priceId == subscription.stripePriceId)
        .firstOrNull;
    final tier = plan == null ? 0 : plans.indexOf(plan) + 1;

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
              Row(
                children: [
                  const Text(
                    'CURRENT PLAN',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                      color: Color(0xFFA9AECB),
                    ),
                  ),
                  const Spacer(),
                  _StatusBadge(active: active),
                ],
              ),
              if (plan != null) ...[
                const SizedBox(height: 10),
                Text(
                  plan.name,
                  style: const TextStyle(
                    fontSize: 44,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: _formatAmount(plan),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      TextSpan(text: ' / ${_formatInterval(plan)}'),
                    ],
                  ),
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFFD7DAEA),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    for (var i = 1; i <= plans.length; i++) ...[
                      if (i > 1) const SizedBox(width: 6),
                      Expanded(
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: i <= tier
                                ? const Color(0xFF8B85FF)
                                : const Color(0xFF2E3458),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              if (!active) ...[
                const SizedBox(height: 12),
                const Text(
                  'Your last payment did not go through.',
                  style: TextStyle(fontSize: 15, color: Color(0xFFD7DAEA)),
                ),
              ],
              const SizedBox(height: 8),
              DefaultTextStyle(
                style: const TextStyle(fontSize: 13, color: Color(0xFFA9AECB)),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  children: [
                    if (plan != null)
                      Text(
                        tier == plans.length
                            ? 'Tier $tier of ${plans.length} · Highest'
                            : 'Tier $tier of ${plans.length}',
                      ),
                    if (periodEnd != null)
                      Text(switch ((cancelling, active)) {
                        (true, _) => 'Cancels on ${_date(periodEnd)}',
                        (false, true) => 'Renews ${_date(periodEnd)}',
                        (false, false) => 'Period ends ${_date(periodEnd)}',
                      }),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        CheckoutCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(
            children: [
              if (active &&
                  !cancelling &&
                  plan != null &&
                  periodEnd != null) ...[
                _detail(
                  'Next payment',
                  '${_formatAmount(plan)} on ${_date(periodEnd)}',
                ),
                const Divider(height: 1),
              ],
              if (plan != null) ...[
                _detail('Billing', 'Every ${_formatInterval(plan)}'),
                const Divider(height: 1),
              ],
              _detail('Member since', _date(subscription.createdAt.toLocal())),
            ],
          ),
        ),
        if (!cancelling) ...[
          const SizedBox(height: 24),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: _dangerColor,
              side: const BorderSide(color: Color(0xFFF1C4C0)),
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            onPressed: () => _cancel(plan),
            child: const Text('Cancel subscription'),
          ),
          if (periodEnd != null) ...[
            const SizedBox(height: 6),
            Text(
              'You keep ${plan?.name ?? 'your plan'} until ${_date(periodEnd)}.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: mutedColor),
            ),
          ],
        ],
      ],
    );
  }

  Widget _detail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 15, color: mutedColor)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: inkColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // The most expensive plan is the highest tier.
  List<SubscriptionPlan> get _sortedPlans =>
      [..._plans]..sort((a, b) => a.unitAmount.compareTo(b.unitAmount));

  Widget _planPicker() {
    final plans = _sortedPlans;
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

class _CancelConfirmation extends StatelessWidget {
  const _CancelConfirmation({
    required this.plan,
    required this.periodEnd,
    required this.wide,
  });

  final SubscriptionPlan? plan;
  final DateTime? periodEnd;

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final name = plan?.name;
    final periodEnd = this.periodEnd;
    final keep = FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: inkColor,
        minimumSize: Size.fromHeight(wide ? 52 : 56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      onPressed: () => Navigator.pop(context, false),
      child: const Text('Keep my plan'),
    );
    final cancel = TextButton(
      style: TextButton.styleFrom(
        foregroundColor: _dangerColor,
        minimumSize: Size.fromHeight(wide ? 52 : 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: wide
              ? const BorderSide(color: Color(0xFFF1C4C0))
              : BorderSide.none,
        ),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      onPressed: () => Navigator.pop(context, true),
      child: Text(wide ? 'Yes, cancel' : 'Yes, cancel subscription'),
    );

    return Padding(
      padding: wide
          ? const EdgeInsets.all(32)
          : const EdgeInsets.fromLTRB(24, 0, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFFDECEA),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.error_outline,
                  color: _dangerColor,
                  size: 26,
                ),
              ),
              const Spacer(),
              if (wide)
                IconButton(
                  tooltip: 'Close',
                  color: mutedColor,
                  onPressed: () => Navigator.pop(context, false),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            name == null
                ? 'Cancel your subscription?'
                : 'Cancel your $name plan?',
            style: const TextStyle(
              fontSize: 26,
              height: 1.2,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: inkColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'You keep everything in ${name ?? 'your plan'} until the end of '
            'this period.',
            style: const TextStyle(
              fontSize: 15,
              height: 1.5,
              color: mutedColor,
            ),
          ),
          const SizedBox(height: 20),
          if (periodEnd != null)
            _CancelFact(
              icon: Icons.calendar_today_outlined,
              child: Text.rich(
                TextSpan(
                  text: '${name ?? 'Your plan'} stays active until ',
                  children: [
                    TextSpan(
                      text: _date(periodEnd),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          const _CancelFact(
            icon: Icons.credit_card_off_outlined,
            child: Text('No more payments after that'),
          ),
          const _CancelFact(
            icon: Icons.autorenew,
            child: Text('Subscribe again any time'),
          ),
          const SizedBox(height: 16),
          if (wide)
            Row(
              children: [
                Expanded(child: cancel),
                const SizedBox(width: 12),
                Expanded(child: keep),
              ],
            )
          else ...[
            keep,
            const SizedBox(height: 8),
            cancel,
          ],
        ],
      ),
    );
  }
}

class _CancelFact extends StatelessWidget {
  const _CancelFact({required this.icon, required this.child});

  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: accentColor),
          const SizedBox(width: 12),
          Expanded(
            child: DefaultTextStyle.merge(
              style: const TextStyle(fontSize: 15, color: inkColor),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

const _dangerColor = Color(0xFFB42318);

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active ? const Color(0x3317A05D) : const Color(0x33F79009),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: active ? const Color(0xFF3DD68C) : const Color(0xFFFFC98A),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            active ? 'Active' : 'Payment due',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: active ? const Color(0xFF7CEBB3) : const Color(0xFFFFC98A),
            ),
          ),
        ],
      ),
    );
  }
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _date(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

String _formatAmount(SubscriptionPlan plan) =>
    '${(plan.unitAmount / 100).toStringAsFixed(2)} ${plan.currency.toUpperCase()}';

String _formatInterval(SubscriptionPlan plan) => plan.intervalCount == 1
    ? plan.interval
    : '${plan.intervalCount} ${plan.interval}s';

String _formatPrice(SubscriptionPlan plan) => plan.intervalCount == 1
    ? '${_formatAmount(plan)} per ${plan.interval}'
    : '${_formatAmount(plan)} every ${_formatInterval(plan)}';
