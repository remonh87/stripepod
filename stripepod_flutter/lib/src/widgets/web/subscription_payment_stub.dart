import 'package:flutter/material.dart';

/// Mobile pays with the payment sheet, so this is never shown there.
class SubscriptionPayment extends StatelessWidget {
  const SubscriptionPayment({
    required this.clientSecret,
    required this.returnPath,
    required this.onError,
    super.key,
  });

  final String clientSecret;
  final String returnPath;
  final void Function(Object error) onError;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
