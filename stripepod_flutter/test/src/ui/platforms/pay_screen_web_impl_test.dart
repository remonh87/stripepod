@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_stripe_web/flutter_stripe_web.dart';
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

  testWidgets('shows the card form after starting the payment', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: PayScreenWebImpl(client: _FakeClient())),
    );
    expect(find.byType(PaymentElement), findsNothing);

    await tester.tap(find.text('Continue to payment'));
    await tester.pump();

    expect(find.byType(PaymentElement), findsOneWidget);
    expect(find.text('Pay \$100.00'), findsOneWidget);
    // Lets the Payment Element's scroll setup finish its timers.
    await tester.pump(const Duration(seconds: 3));
  });
}
