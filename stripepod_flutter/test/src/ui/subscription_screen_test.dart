import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/ui/subscription_screen.dart';

class _FakeClient extends Client {
  _FakeClient() : super('http://localhost:8080/');

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async =>
      Subscription(
            userId: const Uuid().v7obj(),
            stripeCustomerId: 'cus_1',
            stripeSubscriptionId: 'sub_1',
            status: 'active',
            currentPeriodEnd: DateTime(2027, 1, 15),
            createdAt: DateTime(2026, 12, 15),
          )
          as T;
}

void main() {
  testWidgets('shows status and renewal date of an active subscription', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: SubscriptionScreen(client: _FakeClient())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Status: active'), findsOneWidget);
    expect(find.text('Renews on 2027-01-15'), findsOneWidget);
    expect(find.text('Subscribe'), findsNothing);
  });
}
