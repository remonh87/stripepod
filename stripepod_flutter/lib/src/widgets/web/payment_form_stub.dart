import 'package:flutter/material.dart';

/// Mobile pays with the payment sheet, so this is never shown there.
class PaymentForm extends StatelessWidget {
  const PaymentForm({
    required this.clientSecret,
    required this.returnPath,
    required this.label,
    required this.onError,
    super.key,
  });

  final String clientSecret;
  final String returnPath;
  final String label;
  final void Function(Object error) onError;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
