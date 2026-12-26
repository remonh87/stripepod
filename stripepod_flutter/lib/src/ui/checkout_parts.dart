import 'package:flutter/material.dart';
import 'package:stripepod_flutter/src/ui/app_colors.dart';

/// The white, outlined card the checkout is built from.
class CheckoutCard extends StatelessWidget {
  const CheckoutCard({required this.padding, required this.child, super.key});

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: borderColor),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class ProductCard extends StatelessWidget {
  const ProductCard({super.key});

  @override
  Widget build(BuildContext context) {
    return CheckoutCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: const Color(0xFFEEEDFD),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              color: accentColor,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'StripePod demo',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: inkColor,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'One-time purchase',
                  style: TextStyle(fontSize: 14, color: mutedColor),
                ),
              ],
            ),
          ),
          const Text(
            '\$100.00',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: inkColor,
            ),
          ),
        ],
      ),
    );
  }
}

class TotalRow extends StatelessWidget {
  const TotalRow({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Text(
            'Total',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: inkColor,
            ),
          ),
          Spacer(),
          Text(
            '\$100.00',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: inkColor,
            ),
          ),
        ],
      ),
    );
  }
}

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
          for (final (i, (title, body)) in steps.indexed) _step(i, title, body),
        ],
      ),
    );
  }

  Widget _step(int i, String title, String body) {
    final isDone = i < done;
    final isCurrent = i == done;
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
                        '${i + 1}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isCurrent
                              ? accentColor
                              : const Color(0xFF8A90A6),
                        ),
                      ),
              ),
              if (i < steps.length - 1)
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

/// The full-width button at the bottom of a checkout.
class CheckoutButton extends StatelessWidget {
  const CheckoutButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;

  /// Null shows the button as busy.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: accentColor,
        disabledBackgroundColor: const Color(0xFF6E67EA),
        disabledForegroundColor: Colors.white,
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}
