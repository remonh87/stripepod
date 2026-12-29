import 'package:flutter/material.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_card.dart';
import 'package:stripepod_flutter/src/widgets/subscription/format.dart';
import 'package:stripepod_flutter/src/widgets/subscription/highest_tier_card.dart';
import 'package:stripepod_flutter/src/widgets/subscription/status_badge.dart';
import 'package:stripepod_flutter/src/widgets/subscription/upgrade_card.dart';

class SubscriptionOverview extends StatelessWidget {
  const SubscriptionOverview({
    required this.subscription,
    required this.plans,
    required this.plan,
    required this.upgrade,
    required this.onUpgrade,
    required this.onCancel,
    super.key,
  });

  final Subscription subscription;

  /// Every plan, cheapest first; a plan's place in it is its tier.
  final List<SubscriptionPlan> plans;

  /// Null for rows stored before the price was, and for a price no longer
  /// listed.
  final SubscriptionPlan? plan;

  /// The cheapest plan above [plan] the subscription can move to, if any.
  final SubscriptionPlan? upgrade;
  final void Function(String priceId) onUpgrade;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final active = subscription.status == 'active';
    final cancelling = subscription.cancelAtPeriodEnd;
    final periodEnd = subscription.currentPeriodEnd?.toLocal();
    final plan = this.plan;
    final upgrade = this.upgrade;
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
                  StatusBadge(active: active),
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
                        text: formatAmount(plan.unitAmount, plan.currency),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      TextSpan(text: ' / ${formatInterval(plan)}'),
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
                        (true, _) => 'Cancels on ${formatDate(periodEnd)}',
                        (false, true) => 'Renews ${formatDate(periodEnd)}',
                        (false, false) =>
                          'Period ends ${formatDate(periodEnd)}',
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
                _DetailRow(
                  'Next payment',
                  '${formatAmount(plan.unitAmount, plan.currency)} on ${formatDate(periodEnd)}',
                ),
                const Divider(height: 1),
              ],
              if (plan != null) ...[
                _DetailRow('Billing', 'Every ${formatInterval(plan)}'),
                const Divider(height: 1),
              ],
              _DetailRow(
                'Member since',
                formatDate(subscription.createdAt.toLocal()),
              ),
            ],
          ),
        ),
        if (active && !cancelling && plan != null) ...[
          const SizedBox(height: 14),
          if (upgrade != null)
            UpgradeCard(
              plan: plan,
              upgrade: upgrade,
              onPressed: () => onUpgrade(upgrade.priceId),
            )
          else
            const HighestTierCard(),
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
            onPressed: onCancel,
            child: const Text('Cancel subscription'),
          ),
          if (periodEnd != null) ...[
            const SizedBox(height: 6),
            Text(
              'You keep ${plan?.name ?? 'your plan'} until ${formatDate(periodEnd)}.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: mutedColor),
            ),
          ],
        ],
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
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
}

const _dangerColor = Color(0xFFB42318);
