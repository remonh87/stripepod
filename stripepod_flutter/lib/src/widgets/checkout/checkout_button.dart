import 'package:flutter/material.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';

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
