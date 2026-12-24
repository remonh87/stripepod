import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/ui/subscription_screen.dart';

class _FakeClient extends Client {
  _FakeClient({this.status = 'active'}) : super('http://localhost:8080/');

  final String status;
  Object? subscribedPriceId;

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async {
    if (method == 'subscribe') subscribedPriceId = args['priceId'];
    return switch (method) {
          'subscribe' => 'pi_1_secret_2',
          'listPlans' => [
            SubscriptionPlan(
              priceId: 'price_1',
              name: 'Monthly',
              unitAmount: 1000,
              currency: 'usd',
              interval: 'month',
              intervalCount: 1,
            ),
          ],
          _ => Subscription(
            userId: const Uuid().v7obj(),
            stripeCustomerId: 'cus_1',
            stripeSubscriptionId: 'sub_1',
            status: status,
            currentPeriodEnd: DateTime(2027, 1, 15),
            createdAt: DateTime(2026, 12, 15),
          ),
        }
        as T;
  }
}

void main() {
  testWidgets(
    'shows status, renewal and start date of an active subscription',
    (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: SubscriptionScreen(client: _FakeClient())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Active'), findsOneWidget);
      expect(find.text('2027-01-15'), findsOneWidget);
      expect(find.text('2026-12-15'), findsOneWidget);
      expect(find.textContaining('Subscribe to'), findsNothing);
    },
  );

  testWidgets(
    'subscribes to the selected plan; closing the sheet is no error',
    (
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

      final client = _FakeClient(status: 'incomplete');

      await tester.pumpWidget(
        MaterialApp(home: SubscriptionScreen(client: client)),
      );
      await tester.pumpAndSettle();
      expect(find.text('10.00 USD per month'), findsOneWidget);
      await tester.tap(find.text('Subscribe to Monthly'));
      await tester.pumpAndSettle();

      expect(client.subscribedPriceId, 'price_1');
      expect(find.textContaining('Failed'), findsNothing);
      expect(find.text('Subscribe to Monthly'), findsOneWidget);
    },
  );
}
