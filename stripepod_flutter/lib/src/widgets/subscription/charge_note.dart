import 'package:flutter/material.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';

class ChargeNote extends StatelessWidget {
  const ChargeNote({required this.last4, super.key});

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
