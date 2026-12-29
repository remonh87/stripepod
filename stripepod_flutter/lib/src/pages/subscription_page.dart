import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/logic/retry.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_button.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_card.dart';
import 'package:stripepod_flutter/src/wallet_config.dart';

import '../widgets/web/subscription_payment_web.dart'
    if (dart.library.io) '../widgets/web/subscription_payment_stub.dart';

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({
    required this.client,
    this.redirectStatus,
    this.upgradeTo,
    super.key,
  });

  final Client client;

  /// Set by Stripe when the web payment redirects back to this screen.
  final String? redirectStatus;

  /// The price of the upgrade the web payment was for, if it was one.
  final String? upgradeTo;

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  Subscription? _subscription;
  List<SubscriptionPlan> _plans = [];
  String _message = '';
  bool _loading = true;
  String? _clientSecret;
  String _returnPath = 'subscription';
  String? _selectedPriceId;
  bool _choosingUpgrade = false;
  String? _cardLast4;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final upgradeTo = widget.upgradeTo;
    try {
      if (widget.redirectStatus == 'succeeded') {
        _subscription = await _awaitWebhook(
          upgradeTo == null
              ? (subscription) => subscription?.status != 'incomplete'
              : (subscription) => subscription?.stripePriceId == upgradeTo,
        );
      } else {
        _subscription = await widget.client.subscription.getSubscription();
        if (widget.redirectStatus == 'failed') _message = 'Payment failed';
      }
      _plans = await widget.client.subscription.listPlans();
    } catch (e) {
      _message = 'Failed to load the subscription: $e';
    }
    if (mounted) setState(() => _loading = false);
  }

  // The webhook updates the subscription, usually within seconds.
  Future<Subscription?> _awaitWebhook(
    bool Function(Subscription? subscription) done,
  ) {
    return simpleRetry(
      action: widget.client.subscription.getSubscription,
      retryWhen: (subscription) => !done(subscription),
    );
  }

  Future<void> _subscribe(String priceId) => _pay(
    () => widget.client.subscription.subscribe(priceId),
    failure: 'Failed to subscribe',
    returnPath: 'subscription',
    done: (subscription) => subscription?.status != 'incomplete',
  );

  Future<void> _upgrade(String priceId) => _pay(
    () => widget.client.subscription.upgrade(priceId),
    failure: 'Failed to upgrade',
    returnPath: 'subscription?upgrade_to=$priceId',
    done: (subscription) => subscription?.stripePriceId == priceId,
  );

  /// Runs [start] and, when it returns a client secret, confirms that payment
  /// with the payment sheet, or on web the Payment Element, which returns to
  /// [returnPath]. Then waits until the stored subscription is [done].
  Future<void> _pay(
    Future<String?> Function() start, {
    required String failure,
    required String returnPath,
    required bool Function(Subscription? subscription) done,
  }) async {
    setState(() {
      _loading = true;
      _message = '';
    });

    try {
      final clientSecret = await start();
      if (clientSecret != null && kIsWeb) {
        if (mounted) {
          setState(() {
            _clientSecret = clientSecret;
            _returnPath = returnPath;
            _loading = false;
          });
        }
        return;
      }
      if (clientSecret != null) {
        await Stripe.instance.initPaymentSheet(
          paymentSheetParameters: SetupPaymentSheetParameters(
            paymentIntentClientSecret: clientSecret,
            merchantDisplayName: merchantDisplayName,
          ),
        );
        await Stripe.instance.presentPaymentSheet();
      }
      _subscription = await _awaitWebhook(done);
    } on StripeException catch (e) {
      // Closing the payment sheet is not a failure.
      if (e.error.code != FailureCode.Canceled) _message = '$failure: $e';
    } catch (e) {
      _message = '$failure: $e';
    }
    if (mounted) {
      setState(() {
        _choosingUpgrade = false;
        _loading = false;
      });
    }
  }

  Future<void> _loadCard() async {
    try {
      final last4 = await widget.client.subscription.getCardLast4();
      if (mounted) setState(() => _cardLast4 = last4);
    } catch (_) {
      // Only the card is left out; the upgrade itself still works.
    }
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

  // Null for rows stored before the price was, and for a price no longer listed.
  SubscriptionPlan? get _currentPlan => _plans
      .where((plan) => plan.priceId == _subscription?.stripePriceId)
      .firstOrNull;

  List<SubscriptionPlan> _upgradesFor(SubscriptionPlan plan) => [
    for (final other in _sortedPlans)
      if (other.unitAmount > plan.unitAmount &&
          other.interval == plan.interval &&
          other.intervalCount == plan.intervalCount &&
          other.currency == plan.currency)
        other,
  ];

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
        returnPath: _returnPath,
        onError: (error) => setState(() => _message = 'Failed to pay: $error'),
      );
    } else if (subscribed && _choosingUpgrade) {
      content = _planPicker(
        offered: _upgradesFor(_currentPlan!),
        title: 'Upgrade your plan',
        subtitle: 'Your new plan starts right away.',
        action: 'Upgrade to',
        onConfirm: _upgrade,
        footnote: _ChargeNote(last4: _cardLast4),
      );
    } else if (subscribed) {
      content = ListView(children: [_overview(_subscription!)]);
    } else {
      content = _planPicker(
        offered: _sortedPlans,
        title: 'Choose a plan',
        subtitle: 'Billed through Stripe. Cancel any time.',
        action: 'Subscribe to',
        onConfirm: _subscribe,
      );
    }

    final scaffold = Scaffold(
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
    return PopScope(
      canPop: !_choosingUpgrade,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _choosingUpgrade = false);
      },
      child: scaffold,
    );
  }

  Widget _overview(Subscription subscription) {
    final active = subscription.status == 'active';
    final cancelling = subscription.cancelAtPeriodEnd;
    final periodEnd = subscription.currentPeriodEnd?.toLocal();
    final plans = _sortedPlans;
    final plan = _currentPlan;
    final tier = plan == null ? 0 : plans.indexOf(plan) + 1;
    final upgrade = plan == null ? null : _upgradesFor(plan).firstOrNull;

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
                        text: _formatAmount(plan.unitAmount, plan.currency),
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
                  '${_formatAmount(plan.unitAmount, plan.currency)} on ${_date(periodEnd)}',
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
        if (active && !cancelling && plan != null) ...[
          const SizedBox(height: 14),
          if (upgrade != null)
            _UpgradeCard(
              plan: plan,
              upgrade: upgrade,
              onPressed: () {
                setState(() {
                  _selectedPriceId = upgrade.priceId;
                  _choosingUpgrade = true;
                });
                _loadCard();
              },
            )
          else
            const _HighestTierCard(),
        ],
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

  Widget _planPicker({
    required List<SubscriptionPlan> offered,
    required String title,
    required String subtitle,
    required String action,
    required void Function(String priceId) onConfirm,
    Widget? footnote,
  }) {
    final plans = _sortedPlans;
    final selected = offered
        .where((plan) => plan.priceId == _selectedPriceId)
        .firstOrNull;
    final selectedPlan = selected ?? offered.firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                  color: inkColor,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 15, color: mutedColor),
              ),
              const SizedBox(height: 24),
              if (offered.isEmpty)
                const Text(
                  'No plans found in Stripe',
                  style: TextStyle(color: mutedColor),
                ),
              for (final plan in offered) ...[
                _PlanCard(
                  plan: plan,
                  tier: plans.indexOf(plan),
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
            label: '$action ${selectedPlan.name}',
            onPressed: () => onConfirm(selectedPlan.priceId),
          ),
          if (footnote != null) ...[const SizedBox(height: 8), footnote],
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

class _ChargeNote extends StatelessWidget {
  const _ChargeNote({required this.last4});

  /// Null until loaded, and when the subscription has no card.
  final String? last4;

  @override
  Widget build(BuildContext context) {
    final last4 = this.last4;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (last4 != null) ...[
          const Icon(Icons.credit_card, size: 18, color: mutedColor),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            last4 == null
                ? 'You pay the prorated difference today.'
                : 'We charge the prorated difference to card •••• $last4 today.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: mutedColor),
          ),
        ),
      ],
    );
  }
}

class _UpgradeCard extends StatelessWidget {
  const _UpgradeCard({
    required this.plan,
    required this.upgrade,
    required this.onPressed,
  });

  final SubscriptionPlan plan;

  /// The cheapest plan above [plan] the subscription can move to.
  final SubscriptionPlan upgrade;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final difference = _formatAmount(
      upgrade.unitAmount - plan.unitAmount,
      upgrade.currency,
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7FE),
        border: Border.all(color: accentColor, width: 2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardHeading(
            icon: Icons.arrow_upward,
            iconColor: Colors.white,
            iconBackground: accentColor,
            title: 'Want more? Go ${upgrade.name}',
            text:
                '${_formatAmount(upgrade.unitAmount, upgrade.currency)} / '
                '${_formatInterval(upgrade)}, $difference more than '
                '${plan.name}',
          ),
          const SizedBox(height: 14),
          CheckoutButton(
            label: 'Upgrade to ${upgrade.name}',
            onPressed: onPressed,
          ),
        ],
      ),
    );
  }
}

class _HighestTierCard extends StatelessWidget {
  const _HighestTierCard();

  @override
  Widget build(BuildContext context) {
    return const CheckoutCard(
      padding: EdgeInsets.all(18),
      child: _CardHeading(
        icon: Icons.star_outline,
        iconColor: Color(0xFF0F6B42),
        iconBackground: Color(0xFFE2F5EA),
        title: "You're on the highest tier",
        text: 'There is no higher plan to upgrade to.',
      ),
    );
  }
}

class _CardHeading extends StatelessWidget {
  const _CardHeading({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: iconBackground,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: inkColor,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                text,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: mutedColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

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

String _formatAmount(int unitAmount, String currency) =>
    '${(unitAmount / 100).toStringAsFixed(2)} ${currency.toUpperCase()}';

String _formatInterval(SubscriptionPlan plan) => plan.intervalCount == 1
    ? plan.interval
    : '${plan.intervalCount} ${plan.interval}s';

String _formatPrice(SubscriptionPlan plan) => plan.intervalCount == 1
    ? '${_formatAmount(plan.unitAmount, plan.currency)} per ${plan.interval}'
    : '${_formatAmount(plan.unitAmount, plan.currency)} every ${_formatInterval(plan)}';
