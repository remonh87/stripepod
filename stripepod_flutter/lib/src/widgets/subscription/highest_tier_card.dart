import 'package:flutter/material.dart';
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
        iconColor: Color(0xFF0F6B42),
        iconBackground: Color(0xFFE2F5EA),
        title: "You're on the highest tier",
        text: 'There is no higher plan to upgrade to.',
      ),
    );
  }
}
