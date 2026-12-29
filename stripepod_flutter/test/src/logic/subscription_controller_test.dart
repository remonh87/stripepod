import 'package:flutter/services.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/logic/subscription_controller.dart';

class _FakeClient extends Client {
  _FakeClient({
    this.status = 'active',
    this.fails = const {},
    this.upgradeSecret,
    this.cardLast4,
  }) : super('http://localhost:8080/');

  String status;
  String priceId = 'price_1';

  /// The server methods that throw.
  final Set<String> fails;

  /// Returned by upgrade as when the bank asks for 3-D Secure.
  final String? upgradeSecret;
  final String? cardLast4;

  /// Runs before each read of the subscription, as the webhook that changes
  /// it would.
  void Function(int read)? webhook;
  int reads = 0;
  bool cancelled = false;
  final calls = <String>[];

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async {
    if (fails.contains(method)) throw Exception('offline');
    switch (method) {
      case 'subscribe':
        calls.add('subscribe ${args['priceId']}');
        return 'pi_1_secret_2' as T;
      case 'upgrade':
        calls.add('upgrade ${args['priceId']}');
        if (upgradeSecret == null) priceId = args['priceId'] as String;
        return upgradeSecret as T;
      case 'getCardLast4':
        return cardLast4 as T;
      case 'listPlans':
        return [
              for (final (id, amount) in [('price_1', 1000), ('price_2', 2500)])
                SubscriptionPlan(
                  priceId: id,
                  name: id,
                  unitAmount: amount,
                  currency: 'usd',
                  interval: 'month',
                  intervalCount: 1,
                ),
            ]
            as T;
      case 'cancel':
        cancelled = true;
      case 'getSubscription':
        reads++;
        webhook?.call(reads);
    }
    return Subscription(
          userId: const Uuid().v7obj(),
          stripeCustomerId: 'cus_1',
          stripeSubscriptionId: 'sub_1',
          status: status,
          stripePriceId: priceId,
          cancelAtPeriodEnd: cancelled,
          currentPeriodEnd: DateTime(2027, 1, 15),
          createdAt: DateTime(2026, 12, 15),
        )
        as T;
  }
}

// Long enough for every retry of the webhook wait.
const _wait = Duration(seconds: 10);

void main() {
  Object? paymentSheetArguments;

  setUp(() => paymentSheetArguments = null);

  void mockPaymentSheet(WidgetTester tester, {required bool confirmed}) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter.stripe/payments', JSONMethodCodec()),
      (call) async {
        if (call.method == 'initPaymentSheet') {
          paymentSheetArguments = call.arguments;
        }
        if (call.method == 'presentPaymentSheet' && !confirmed) {
          return {
            'error': {'code': 'Canceled'},
          };
        }
        return <String, dynamic>{};
      },
    );
    Stripe.publishableKey = 'pk_test_mock';
    // Stripe keeps the settings future of an earlier test, which never
    // completes in this one.
    Stripe.instance.markNeedsSettings();
  }

  testWidgets('load fetches the subscription and the plans', (tester) async {
    final controller = SubscriptionController(_FakeClient());
    expect(controller.loading, isTrue);

    await controller.load();

    expect(controller.subscription?.status, 'active');
    expect(controller.plans, hasLength(2));
    expect(controller.message, isEmpty);
    expect(controller.loading, isFalse);
  });

  testWidgets('a failed load reports the failure', (tester) async {
    final controller = SubscriptionController(
      _FakeClient(fails: {'listPlans'}),
    );

    await controller.load();

    expect(
      controller.message,
      'Failed to load the subscription: Exception: offline',
    );
    expect(controller.loading, isFalse);
  });

  testWidgets('back from a web payment, load waits for the webhook to '
      'activate the subscription', (tester) async {
    final client = _FakeClient(status: 'incomplete');
    client.webhook = (read) {
      if (read == 3) client.status = 'active';
    };
    final controller = SubscriptionController(client);

    controller.load(redirectStatus: 'succeeded');
    await tester.pump(_wait);

    expect(controller.subscription?.status, 'active');
    expect(client.reads, 3);
    expect(controller.loading, isFalse);
  });

  testWidgets('back from a web upgrade payment, load waits for the webhook to '
      'store the new price', (tester) async {
    final client = _FakeClient();
    client.webhook = (read) {
      if (read == 2) client.priceId = 'price_2';
    };
    final controller = SubscriptionController(client);

    controller.load(redirectStatus: 'succeeded', upgradeTo: 'price_2');
    await tester.pump(_wait);

    expect(controller.subscription?.stripePriceId, 'price_2');
    expect(client.reads, 2);
  });

  testWidgets('back from a failed web payment, load says so', (tester) async {
    final controller = SubscriptionController(_FakeClient());

    await controller.load(redirectStatus: 'failed');

    expect(controller.message, 'Payment failed');
    expect(controller.subscription, isNotNull);
  });

  testWidgets('subscribing pays with the payment sheet and waits for the '
      'webhook', (tester) async {
    final client = _FakeClient(status: 'incomplete');
    client.webhook = (read) {
      if (read == 2) client.status = 'active';
    };
    mockPaymentSheet(tester, confirmed: true);
    final controller = SubscriptionController(client);

    controller.subscribe('price_1');
    await tester.pump(_wait);

    expect(client.calls, ['subscribe price_1']);
    expect(paymentSheetArguments.toString(), contains('pi_1_secret_2'));
    expect(controller.subscription?.status, 'active');
    expect(controller.message, isEmpty);
    expect(controller.loading, isFalse);
  });

  testWidgets('closing the payment sheet is not an error', (tester) async {
    mockPaymentSheet(tester, confirmed: false);
    final client = _FakeClient(status: 'incomplete');
    final controller = SubscriptionController(client);

    controller.subscribe('price_1');
    await tester.pump(_wait);

    expect(controller.message, isEmpty);
    expect(controller.loading, isFalse);
    expect(client.reads, 0);
  });

  testWidgets('a failed subscribe or upgrade says which one failed', (
    tester,
  ) async {
    final controller = SubscriptionController(
      _FakeClient(fails: {'subscribe', 'upgrade'}),
    );
    await controller.load();

    await controller.subscribe('price_1');
    expect(controller.message, 'Failed to subscribe: Exception: offline');

    controller.openUpgradePicker('price_2');
    await controller.upgrade('price_2');
    expect(controller.message, 'Failed to upgrade: Exception: offline');
    expect(controller.subscription?.stripePriceId, 'price_1');
    expect(controller.choosingUpgrade, isFalse);
    expect(controller.loading, isFalse);
  });

  testWidgets('an upgrade the card pays right away opens no payment sheet', (
    tester,
  ) async {
    final client = _FakeClient();
    final controller = SubscriptionController(client);
    controller.openUpgradePicker('price_2');

    controller.upgrade('price_2');
    await tester.pump(_wait);

    expect(client.calls, ['upgrade price_2']);
    expect(paymentSheetArguments, isNull);
    expect(controller.subscription?.stripePriceId, 'price_2');
    expect(controller.choosingUpgrade, isFalse);
    expect(controller.message, isEmpty);
  });

  testWidgets('an upgrade that needs 3-D Secure pays with the payment sheet', (
    tester,
  ) async {
    final client = _FakeClient(upgradeSecret: 'pi_up_secret_1');
    client.webhook = (read) {
      if (read == 2) client.priceId = 'price_2';
    };
    mockPaymentSheet(tester, confirmed: true);
    final controller = SubscriptionController(client);

    controller.upgrade('price_2');
    await tester.pump(_wait);

    expect(paymentSheetArguments.toString(), contains('pi_up_secret_1'));
    expect(controller.subscription?.stripePriceId, 'price_2');
    expect(client.reads, 2);
    expect(controller.message, isEmpty);
  });

  testWidgets('cancelling keeps the subscription until the period ends', (
    tester,
  ) async {
    final controller = SubscriptionController(_FakeClient());

    await controller.cancel();

    expect(controller.subscription?.cancelAtPeriodEnd, isTrue);
    expect(controller.message, isEmpty);
    expect(controller.loading, isFalse);
  });

  testWidgets('a failed cancel reports the failure and changes nothing', (
    tester,
  ) async {
    final controller = SubscriptionController(_FakeClient(fails: {'cancel'}));
    await controller.load();

    await controller.cancel();

    expect(controller.message, 'Failed to cancel: Exception: offline');
    expect(controller.subscription?.cancelAtPeriodEnd, isFalse);
    expect(controller.loading, isFalse);
  });

  testWidgets(
    'opening the upgrade picker selects the plan and loads the card',
    (
      tester,
    ) async {
      final controller = SubscriptionController(_FakeClient(cardLast4: '4242'));

      controller.openUpgradePicker('price_2');
      await tester.pump();

      expect(controller.choosingUpgrade, isTrue);
      expect(controller.selectedPriceId, 'price_2');
      expect(controller.cardLast4, '4242');
    },
  );

  testWidgets('the upgrade picker opens without the card when it cannot be '
      'loaded', (tester) async {
    final controller = SubscriptionController(
      _FakeClient(fails: {'getCardLast4'}),
    );

    controller.openUpgradePicker('price_2');
    await tester.pump();

    expect(controller.choosingUpgrade, isTrue);
    expect(controller.cardLast4, isNull);
    expect(controller.message, isEmpty);
  });

  testWidgets('disposing during the webhook wait throws nothing', (
    tester,
  ) async {
    final controller = SubscriptionController(
      _FakeClient(status: 'incomplete'),
    );

    final loading = controller.load(redirectStatus: 'succeeded');
    controller.dispose();
    await tester.pump(_wait);

    await expectLater(loading, completes);
  });
}
