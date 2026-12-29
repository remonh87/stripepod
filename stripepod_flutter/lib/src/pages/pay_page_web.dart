import 'package:flutter/material.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'pay_page_web_impl.dart' if (dart.library.io) 'pay_page_web_stub.dart';

class PayPageWeb extends StatelessWidget {
  const PayPageWeb({
    required this.client,
    super.key,
  });

  final Client client;

  @override
  Widget build(BuildContext context) {
    return PayPageWebImpl(client: client);
  }
}
