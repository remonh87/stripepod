import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/ui/subscription_screen.dart';

class _FakeClient extends Client {
  _FakeClient({
    this.status = 'active',
    this.priceId = 'price_1',
    this.cancelFails = false,
    this.upgradeFails = false,
    this.upgradeSecret,
    this.cardLast4,
    this.cardFails = false,
  }) : super('http://localhost:8080/');

  final String status;
  String? priceId;
  final bool cancelFails;
  final bool upgradeFails;

  /// Returned by upgrade as when the bank asks for 3-D Secure.
  final String? upgradeSecret;
  final String? cardLast4;
  final bool cardFails;
  Object? paymentSheetArguments;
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
      if (upgradeFails) throw Exception('Payment failed');
      if (upgradeSecret == null) priceId = args['priceId'] as String;
    }
    if (method == 'getCardLast4' && cardFails) {
      throw Exception('Stripe is down');
    }
    if (method == 'cancel') {
      cancelCalls++;
      if (cancelFails) throw Exception('Stripe is down');
    }
    return switch (method) {
          'subscribe' => 'pi_1_secret_2',
          'upgrade' => upgradeSecret,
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
      MaterialApp(home: SubscriptionScreen(client: _FakeClient())),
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
      MaterialApp(home: SubscriptionScreen(client: _FakeClient(priceId: null))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Renews 15 Jan 2027'), findsOneWidget);
    expect(find.text('15 Dec 2026'), findsOneWidget);
    expect(find.textContaining('Tier'), findsNothing);
    expect(find.text('Billing'), findsNothing);
  });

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

  Future<void> openCancelSheet(WidgetTester tester, _FakeClient client) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: SubscriptionScreen(client: client)),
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
    await openCancelSheet(tester, client);

    await tester.tap(find.text('Yes, cancel subscription'));
    await tester.pumpAndSettle();

    expect(client.cancelCalls, 1);
    expect(find.text('Cancels on 15 Jan 2027'), findsOneWidget);
    expect(find.text('Cancel subscription'), findsNothing);
    expect(find.text('Next payment'), findsNothing);
  });

  testWidgets('keeping the plan calls nothing', (tester) async {
    final client = _FakeClient();
    await openCancelSheet(tester, client);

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
    await openCancelSheet(tester, client);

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
      MaterialApp(home: SubscriptionScreen(client: client)),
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

  testWidgets('without the card the upgrade picker still upgrades', (
    tester,
  ) async {
    final client = _FakeClient(cardFails: true);
    await openUpgradePicker(tester, client);

    expect(find.text('You pay the prorated difference today.'), findsOneWidget);
    await tester.tap(find.text('Upgrade to Pro'));
    await tester.pumpAndSettle();
    expect(client.upgradedPriceId, 'price_2');
    expect(find.textContaining('Failed'), findsNothing);
  });

  testWidgets('the highest tier offers no upgrade', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SubscriptionScreen(client: _FakeClient(priceId: 'price_2')),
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

  testWidgets('a failed upgrade shows the error and keeps the plan', (
    tester,
  ) async {
    await openUpgradePicker(tester, _FakeClient(upgradeFails: true));

    await tester.tap(find.text('Upgrade to Pro'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Failed to upgrade'), findsOneWidget);
    expect(find.text('Monthly'), findsOneWidget);
    expect(find.text('Want more? Go Pro'), findsOneWidget);
  });

  // On success the webhook stores the new price, as Stripe's would.
  void mockPaymentSheet(
    WidgetTester tester,
    _FakeClient client, {
    required bool confirmed,
  }) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter.stripe/payments', JSONMethodCodec()),
      (call) async {
        if (call.method == 'initPaymentSheet') {
          client.paymentSheetArguments = call.arguments;
        }
        if (call.method != 'presentPaymentSheet') return <String, dynamic>{};
        if (!confirmed) {
          return {
            'error': {'code': 'Canceled'},
          };
        }
        client.priceId = 'price_2';
        return <String, dynamic>{};
      },
    );
    Stripe.publishableKey = 'pk_test_mock';
    // Stripe keeps the settings future of an earlier test, which never
    // completes in this one.
    Stripe.instance.markNeedsSettings();
  }

  testWidgets('closing the 3-D Secure payment keeps the plan, no error', (
    tester,
  ) async {
    final client = _FakeClient(upgradeSecret: 'pi_up_secret_1');
    mockPaymentSheet(tester, client, confirmed: false);
    await openUpgradePicker(tester, client);

    await tester.tap(find.text('Upgrade to Pro'));
    await tester.pumpAndSettle();

    expect(
      client.paymentSheetArguments.toString(),
      contains('pi_up_secret_1'),
    );
    expect(find.textContaining('Failed'), findsNothing);
    expect(find.text('Monthly'), findsOneWidget);
  });

  testWidgets('after the 3-D Secure payment shows the new plan', (
    tester,
  ) async {
    final client = _FakeClient(upgradeSecret: 'pi_up_secret_1');
    mockPaymentSheet(tester, client, confirmed: true);
    await openUpgradePicker(tester, client);

    await tester.tap(find.text('Upgrade to Pro'));
    await tester.pumpAndSettle();

    expect(find.text('Pro'), findsOneWidget);
    expect(find.text('Tier 2 of 4'), findsOneWidget);
  });
}
