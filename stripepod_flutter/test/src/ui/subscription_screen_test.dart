import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/ui/subscription_screen.dart';

class _FakeClient extends Client {
  _FakeClient({this.status = 'active'}) : super('http://localhost:8080/');

  final String status;

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async =>
      (method == 'subscribe'
              ? 'pi_1_secret_2'
              : Subscription(
                  userId: const Uuid().v7obj(),
                  stripeCustomerId: 'cus_1',
                  stripeSubscriptionId: 'sub_1',
                  status: status,
                  currentPeriodEnd: DateTime(2027, 1, 15),
                  createdAt: DateTime(2026, 12, 15),
                ))
          as T;
}

void main() {
  testWidgets('shows status and period end of an active subscription', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: SubscriptionScreen(client: _FakeClient())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Status: active'), findsOneWidget);
    expect(find.text('Current period ends on 2027-01-15'), findsOneWidget);
    expect(find.text('Subscribe'), findsNothing);
  });

  testWidgets('shows no error when the payment sheet is closed', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter.stripe/payments', JSONMethodCodec()),
      (call) async => call.method == 'presentPaymentSheet'
          ? {
              'error': {'code': 'Canceled'},
            }
          : <String, dynamic>{},
    );
    Stripe.publishableKey = 'pk_test_mock';

    await tester.pumpWidget(
      MaterialApp(
        home: SubscriptionScreen(client: _FakeClient(status: 'incomplete')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Subscribe'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Failed'), findsNothing);
    expect(find.text('Subscribe'), findsOneWidget);
  });
}
