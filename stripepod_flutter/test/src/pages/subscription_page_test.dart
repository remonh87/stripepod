import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/pages/subscription_page.dart';

class _FakeClient extends Client {
  _FakeClient({
    this.status = 'active',
    this.priceId = 'price_1',
    this.cancelFails = false,
    this.cardLast4,
  }) : super('http://localhost:8080/');

  final String status;
  String? priceId;
  final bool cancelFails;
  final String? cardLast4;
  Object? subscribedPriceId;
  Object? upgradedPriceId;
  int cancelCalls = 0;

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async {
    if (method == 'subscribe') subscribedPriceId = args['priceId'];
    if (method == 'upgrade') {
      upgradedPriceId = args['priceId'];
      priceId = args['priceId'] as String;
    }
    if (method == 'cancel') {
      cancelCalls++;
      if (cancelFails) throw Exception('Stripe is down');
    }
    return switch (method) {
          'subscribe' => 'pi_1_secret_2',
          'upgrade' => null,
          'getCardLast4' => cardLast4,
          'listPlans' => [
            SubscriptionPlan(
              priceId: 'price_1',
              name: 'Monthly',
              unitAmount: 1000,
              currency: 'usd',
              interval: 'month',
              intervalCount: 1,
            ),
            SubscriptionPlan(
              priceId: 'price_2',
              name: 'Pro',
              unitAmount: 2500,
              currency: 'usd',
              interval: 'month',
              intervalCount: 1,
            ),
            SubscriptionPlan(
              priceId: 'price_3',
              name: 'Yearly',
              unitAmount: 9000,
              currency: 'usd',
              interval: 'year',
              intervalCount: 1,
            ),
            SubscriptionPlan(
              priceId: 'price_4',
              name: 'Euro',
              unitAmount: 3000,
              currency: 'eur',
              interval: 'month',
              intervalCount: 1,
            ),
          ],
          _ => Subscription(
            userId: const Uuid().v7obj(),
            stripeCustomerId: 'cus_1',
            stripeSubscriptionId: 'sub_1',
            status: status,
            stripePriceId: priceId,
            cancelAtPeriodEnd: cancelCalls > 0,
            currentPeriodEnd: DateTime(2027, 1, 15),
            createdAt: DateTime(2026, 12, 15),
          ),
        }
        as T;
  }
}

void main() {
  testWidgets('shows the plan, tier and dates of an active subscription', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: SubscriptionPage(client: _FakeClient())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Monthly'), findsOneWidget);
    expect(find.text('10.00 USD / month', findRichText: true), findsOneWidget);
    expect(find.text('Tier 1 of 4'), findsOneWidget);
    expect(find.text('Renews 15 Jan 2027'), findsOneWidget);
    expect(find.text('10.00 USD on 15 Jan 2027'), findsOneWidget);
    expect(find.text('Every month'), findsOneWidget);
    expect(find.text('15 Dec 2026'), findsOneWidget);
    expect(find.textContaining('Subscribe to'), findsNothing);
  });

  testWidgets('without a stored price still shows status and dates', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: SubscriptionPage(client: _FakeClient(priceId: null))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Renews 15 Jan 2027'), findsOneWidget);
    expect(find.text('15 Dec 2026'), findsOneWidget);
    expect(find.textContaining('Tier'), findsNothing);
    expect(find.text('Billing'), findsNothing);
  });

  testWidgets('the plan picker subscribes to the picked plan', (
    tester,
  ) async {
    // Subscribing always opens the payment sheet; here the user closes it.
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
      MaterialApp(home: SubscriptionPage(client: client)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Choose a plan'), findsOneWidget);
    expect(find.text('10.00 USD per month'), findsOneWidget);
    await tester.tap(find.text('Pro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Subscribe to Pro'));
    await tester.pumpAndSettle();

    expect(client.subscribedPriceId, 'price_2');
  });

  Future<void> openCancelDialog(WidgetTester tester, _FakeClient client) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: SubscriptionPage(client: client)),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Cancel subscription'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel subscription'));
    await tester.pumpAndSettle();
    expect(find.text('Cancel your Monthly plan?'), findsOneWidget);
  }

  testWidgets('confirming the cancel shows the end date and hides Cancel', (
    tester,
  ) async {
    final client = _FakeClient();
    await openCancelDialog(tester, client);

    await tester.tap(find.text('Yes, cancel subscription'));
    await tester.pumpAndSettle();

    expect(client.cancelCalls, 1);
    expect(find.text('Cancels on 15 Jan 2027'), findsOneWidget);
    expect(find.text('Cancel subscription'), findsNothing);
    expect(find.text('Next payment'), findsNothing);
  });

  testWidgets('keeping the plan calls nothing', (tester) async {
    final client = _FakeClient();
    await openCancelDialog(tester, client);

    await tester.tap(find.text('Keep my plan'));
    await tester.pumpAndSettle();

    expect(client.cancelCalls, 0);
    expect(find.text('Cancel your Monthly plan?'), findsNothing);
    expect(find.text('Renews 15 Jan 2027'), findsOneWidget);
  });

  testWidgets('a failed cancel shows an error and keeps the overview', (
    tester,
  ) async {
    final client = _FakeClient(cancelFails: true);
    await openCancelDialog(tester, client);

    await tester.tap(find.text('Yes, cancel subscription'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Failed to cancel'), findsOneWidget);
    expect(find.text('Renews 15 Jan 2027'), findsOneWidget);
    expect(find.text('Cancel subscription'), findsOneWidget);
  });

  Future<void> openUpgradePicker(
    WidgetTester tester,
    _FakeClient client,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: SubscriptionPage(client: client)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Want more? Go Pro'), findsOneWidget);
    await tester.ensureVisible(find.text('Upgrade to Pro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upgrade to Pro'));
    await tester.pumpAndSettle();
  }

  testWidgets('the upgrade picker offers only dearer plans billed alike', (
    tester,
  ) async {
    await openUpgradePicker(tester, _FakeClient());

    expect(find.text('Upgrade your plan'), findsOneWidget);
    expect(find.text('Pro'), findsOneWidget);
    expect(find.text('Monthly'), findsNothing);
    expect(find.text('Yearly'), findsNothing);
    expect(find.text('Euro'), findsNothing);
    expect(find.text('You pay the prorated difference today.'), findsOneWidget);
  });

  testWidgets('the upgrade picker shows the card that is charged', (
    tester,
  ) async {
    await openUpgradePicker(tester, _FakeClient(cardLast4: '4242'));

    expect(
      find.text('We charge the prorated difference to card •••• 4242 today.'),
      findsOneWidget,
    );
  });

  testWidgets('the highest tier offers no upgrade', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SubscriptionPage(client: _FakeClient(priceId: 'price_2')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("You're on the highest tier"), findsOneWidget);
    expect(find.textContaining('Upgrade to'), findsNothing);
  });

  testWidgets('upgrading calls upgrade and shows the new plan', (
    tester,
  ) async {
    final client = _FakeClient();
    await openUpgradePicker(tester, client);

    await tester.tap(find.text('Upgrade to Pro'));
    await tester.pumpAndSettle();

    expect(client.upgradedPriceId, 'price_2');
    expect(find.text('Pro'), findsOneWidget);
    expect(find.text('Tier 2 of 4'), findsOneWidget);
    expect(find.textContaining('Failed'), findsNothing);
  });
}
