import 'package:flutter/material.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/checkout/checkout_card.dart';

/// The steps of a payment as a vertical list; the first [done] are ticked
/// and the one after them is the current step.
class PaymentSteps extends StatelessWidget {
  const PaymentSteps({required this.steps, required this.done, super.key});

  final List<(String title, String body)> steps;
  final int done;

  @override
  Widget build(BuildContext context) {
    return CheckoutCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PAYMENT STATUS',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              color: mutedColor,
            ),
          ),
          const SizedBox(height: 16),
          for (final (i, (title, body)) in steps.indexed)
            _Step(
              number: i + 1,
              title: title,
              body: body,
              isDone: i < done,
              isCurrent: i == done,
              isLast: i == steps.length - 1,
            ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.title,
    required this.body,
    required this.isDone,
    required this.isCurrent,
    required this.isLast,
  });

  final int number;
  final String title;
  final String body;
  final bool isDone;
  final bool isCurrent;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDone ? successColor : Colors.white,
                  border: Border.all(
                    width: 2,
                    color: isDone
                        ? successColor
                        : isCurrent
                        ? accentColor
                        : const Color(0xFFD5D8E3),
                  ),
                ),
                child: isDone
                    ? const Icon(Icons.check, size: 16, color: Colors.white)
                    : Text(
                        '$number',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isCurrent
                              ? accentColor
                              : const Color(0xFF8A90A6),
                        ),
                      ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: isDone ? successColor : borderColor,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDone || isCurrent ? inkColor : mutedColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    body,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: mutedColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
