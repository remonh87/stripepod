import 'package:flutter/material.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_card.dart';
import 'package:stripepod_flutter/src/widgets/subscription/card_heading.dart';

class HighestTierCard extends StatelessWidget {
  const HighestTierCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const CheckoutCard(
      padding: EdgeInsets.all(18),
      child: CardHeading(
        icon: Icons.star_outline,
        iconColor: successInk,
        iconBackground: successTint,
        title: "You're on the highest tier",
        text: 'There is no higher plan to upgrade to.',
      ),
    );
  }
}
