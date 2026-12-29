import 'package:flutter/material.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';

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
