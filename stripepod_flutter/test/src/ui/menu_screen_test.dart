import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/ui/menu_screen.dart';

class _FakeClient extends Client {
  _FakeClient(this.status) : super('http://localhost:8080/');

  /// The status of the user's subscription; null when there is none.
  final String? status;

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async {
    final status = this.status;
    return (status == null
            ? null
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
}

class _FailingClient extends Client {
  _FailingClient() : super('http://localhost:8080/');

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async => throw Exception('offline');
}

void main() {
  testWidgets('the subscription card shows the subscription status', (
    tester,
  ) async {
    const cases = {
      'active': ('Active', 'Renews on 2027-01-15.', 'Manage subscription'),
      'past_due': (
        'Payment due',
        'Your last payment did not go through.',
        'Manage subscription',
      ),
      null: (
        null,
        'Pick a monthly plan. Upgrade or cancel any time.',
        'See plans',
      ),
    };
    for (final MapEntry(key: status, value: (badge, text, action))
        in cases.entries) {
      await tester.pumpWidget(
        MaterialApp(
          home: MenuScreen(key: UniqueKey(), client: _FakeClient(status)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('One-time payment'), findsOneWidget);
      if (badge != null) expect(find.text(badge), findsOneWidget);
      expect(find.text(text), findsOneWidget, reason: '$status');
      expect(find.text(action), findsOneWidget, reason: '$status');
    }
  });

  testWidgets('says so when the subscription cannot be loaded', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: MenuScreen(client: _FailingClient())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not load your subscription.'), findsOneWidget);
    expect(find.text('See plans'), findsOneWidget);
  });
}
