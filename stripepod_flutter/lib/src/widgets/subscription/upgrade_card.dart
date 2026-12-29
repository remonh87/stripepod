import 'package:flutter/material.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_button.dart';
import 'package:stripepod_flutter/src/widgets/subscription/card_heading.dart';
import 'package:stripepod_flutter/src/widgets/subscription/format.dart';

class UpgradeCard extends StatelessWidget {
  const UpgradeCard({
    required this.plan,
    required this.upgrade,
    required this.onPressed,
    super.key,
  });

  final SubscriptionPlan plan;

  /// The cheapest plan above [plan] the subscription can move to.
  final SubscriptionPlan upgrade;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final difference = formatAmount(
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
          CardHeading(
            icon: Icons.arrow_upward,
            iconColor: Colors.white,
            iconBackground: accentColor,
            title: 'Want more? Go ${upgrade.name}',
            text:
                '${formatAmount(upgrade.unitAmount, upgrade.currency)} / '
                '${formatInterval(upgrade)}, $difference more than '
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
