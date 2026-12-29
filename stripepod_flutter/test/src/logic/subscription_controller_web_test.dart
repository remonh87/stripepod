@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/logic/subscription_controller.dart';

class _FakeClient extends Client {
  _FakeClient() : super('http://localhost:8080/');

  int reads = 0;

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async {
    if (method == 'getSubscription') reads++;
    return 'pi_1_secret_2' as T;
  }
}

void main() {
  testWidgets('on the web a payment is handed to the page with the path to '
      'return to', (tester) async {
    final client = _FakeClient();
    final controller = SubscriptionController(client);

    await controller.subscribe('price_1');
    expect(controller.clientSecret, 'pi_1_secret_2');
    expect(controller.returnPath, 'subscription');

    await controller.upgrade('price_2');
    expect(controller.returnPath, 'subscription?upgrade_to=price_2');
    expect(controller.loading, isFalse);
    expect(client.reads, 0);
  });
}
