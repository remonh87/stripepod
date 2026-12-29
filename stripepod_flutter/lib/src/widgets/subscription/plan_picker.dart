import 'package:flutter/material.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_button.dart';
import 'package:stripepod_flutter/src/widgets/subscription/plan_card.dart';

class PlanPicker extends StatelessWidget {
  const PlanPicker({
    required this.plans,
    required this.offered,
    required this.selectedPriceId,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.onSelect,
    required this.onConfirm,
    this.footnote,
    super.key,
  });

  /// Every plan, cheapest first; a plan's place in it is its tier.
  final List<SubscriptionPlan> plans;
  final List<SubscriptionPlan> offered;
  final String? selectedPriceId;
  final String title;
  final String subtitle;
  final String action;
  final void Function(String priceId) onSelect;
  final void Function(String priceId) onConfirm;
  final Widget? footnote;

  @override
  Widget build(BuildContext context) {
    final footnote = this.footnote;
    final selected = offered
        .where((plan) => plan.priceId == selectedPriceId)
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
                PlanCard(
                  plan: plan,
                  tier: plans.indexOf(plan),
                  tiers: plans.length,
                  selected: plan == selectedPlan,
                  onTap: () => onSelect(plan.priceId),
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
