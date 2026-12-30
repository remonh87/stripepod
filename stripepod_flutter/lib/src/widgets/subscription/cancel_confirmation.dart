import 'package:flutter/material.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/format.dart';

/// Asks whether to cancel. Show it with [showDialog], which completes with true
/// when the user confirms.
class CancelConfirmation extends StatelessWidget {
  const CancelConfirmation({
    required this.plan,
    required this.periodEnd,
    super.key,
  });

  final SubscriptionPlan? plan;
  final DateTime? periodEnd;

  @override
  Widget build(BuildContext context) {
    final name = plan?.name;
    final periodEnd = this.periodEnd;

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.all(24),
      constraints: const BoxConstraints(maxWidth: 480),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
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
                    color: dangerTint,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.error_outline,
                    color: dangerColor,
                    size: 26,
                  ),
                ),
                const Spacer(),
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
                        text: formatDate(periodEnd),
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
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: inkColor,
                minimumSize: const Size.fromHeight(56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep my plan'),
            ),
            const SizedBox(height: 8),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: dangerColor,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes, cancel subscription'),
            ),
          ],
        ),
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
