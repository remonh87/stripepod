import 'package:flutter/material.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';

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
