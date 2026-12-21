@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/ui/platforms/pay_screen_web_impl.dart';

class _FakeClient extends Client {
  _FakeClient() : super('http://localhost:8080/');

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async =>
      StripePaymentInfo(paymentIntentId: 'pi_1', clientSecret: 'pi_1_secret_2')
          as T;
}

void main() {
  testWidgets('shows the demo product in the order summary', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PayScreenWebImpl(client: Client('http://localhost:8080/')),
      ),
    );

    expect(find.text('StripePod demo'), findsOneWidget);
    expect(find.textContaining('Arkbridge'), findsNothing);
  });

  testWidgets('hides the subscription button during a checkout', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: PayScreenWebImpl(client: _FakeClient())),
    );
    expect(find.text('Subscription'), findsOneWidget);

    await tester.tap(find.text('Checkout'));
    await tester.pump();

    expect(find.text('Subscription'), findsNothing);
    // Lets the Payment Element's scroll setup finish its timers.
    await tester.pump(const Duration(seconds: 3));
  });
}
