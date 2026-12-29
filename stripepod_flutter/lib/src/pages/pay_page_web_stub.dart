import 'package:flutter/material.dart';
import 'package:stripepod_client/stripepod_client.dart';

/// Stub implementation for non-web platforms
/// This should never be called on non-web platforms
class PayPageWebImpl extends StatelessWidget {
  const PayPageWebImpl({
    required this.client,
    super.key,
  });

  final Client client;

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Text('Web-only feature'),
      ),
    );
  }
}
