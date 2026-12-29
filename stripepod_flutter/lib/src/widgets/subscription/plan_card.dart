import 'package:flutter/material.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/subscription/format.dart';

class PlanCard extends StatelessWidget {
  const PlanCard({
    required this.plan,
    required this.tier,
    required this.tiers,
    required this.selected,
    required this.onTap,
    super.key,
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
                      formatPrice(plan),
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
