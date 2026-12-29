import 'package:flutter/services.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/logic/payment_controller.dart';

class _FakeClient extends Client {
  _FakeClient({
    this.statuses = const [PaymentStatus.succeeded],
    this.payFails = false,
  }) : super('http://localhost:8080/');

  /// What the server reports for the payment, check after check; the last one
  /// repeats. Empty makes every check fail.
  final List<PaymentStatus> statuses;
  final bool payFails;
  int checks = 0;

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async {
    if (method == 'pay') {
      if (payFails) throw Exception('offline');
      return StripePaymentInfo(
            paymentIntentId: 'pi_1',
            clientSecret: 'pi_1_secret_2',
          )
          as T;
    }
    if (statuses.isEmpty) throw Exception('offline');
    final status = checks < statuses.length ? statuses[checks] : statuses.last;
    checks++;
    return Payment(
          stripeId: args['stripeIntentId'] as String,
          amount: 10000,
          currency: 'usd',
          status: status,
          createdAt: DateTime(2026, 12, 26),
        )
        as T;
  }
}

// Long enough for every retry of the webhook wait.
const _wait = Duration(seconds: 10);

void main() {
  Object? paymentSheetArguments;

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

  testWidgets(
    'the payment sheet flow reports each step until Stripe confirms',
    (
      tester,
    ) async {
      mockPaymentSheet(tester, confirmed: true);
      final controller = PaymentController(
        _FakeClient(statuses: [PaymentStatus.pending, PaymentStatus.succeeded]),
      );
      final steps = <int>[];
      controller.addListener(() => steps.add(controller.stepsDone));

      controller.payWithPaymentSheet();
      await tester.pump(_wait);

      expect(steps, [0, 1, 2, 3]);
      expect(paymentSheetArguments.toString(), contains('pi_1_secret_2'));
      expect(controller.message, isEmpty);
      expect(controller.loading, isFalse);
    },
  );

  testWidgets('a payment Stripe does not confirm reports its status', (
    tester,
  ) async {
    mockPaymentSheet(tester, confirmed: true);
    final controller = PaymentController(
      _FakeClient(statuses: [PaymentStatus.failed]),
    );

    controller.payWithPaymentSheet();
    await tester.pump(_wait);

    expect(controller.message, 'Payment status: failed');
    expect(controller.stepsDone, 2);
    expect(controller.loading, isFalse);
  });

  testWidgets('closing the payment sheet reports a failure and starts over', (
    tester,
  ) async {
    mockPaymentSheet(tester, confirmed: false);
    final client = _FakeClient();
    final controller = PaymentController(client);

    controller.payWithPaymentSheet();
    await tester.pump(_wait);

    expect(controller.message, startsWith('Failed to pay: '));
    expect(controller.stepsDone, 0);
    expect(controller.loading, isFalse);
    expect(client.checks, 0);
  });

  testWidgets('starting a web payment hands over the client secret', (
    tester,
  ) async {
    final controller = PaymentController(_FakeClient());

    await controller.startPayment();

    expect(controller.clientSecret, 'pi_1_secret_2');
    expect(controller.message, isEmpty);
    expect(controller.loading, isFalse);
  });

  testWidgets('a web payment that cannot start reports the failure', (
    tester,
  ) async {
    final controller = PaymentController(_FakeClient(payFails: true));

    await controller.startPayment();

    expect(controller.clientSecret, isNull);
    expect(controller.message, 'Failed to pay: Exception: offline');
    expect(controller.loading, isFalse);
  });

  testWidgets('a web payment the form cannot confirm reports the failure', (
    tester,
  ) async {
    final controller = PaymentController(_FakeClient());
    await controller.startPayment();

    controller.paymentFailed('card declined');

    expect(controller.message, 'Failed to pay: card declined');
    expect(controller.clientSecret, 'pi_1_secret_2');
  });

  testWidgets('checking a payment waits until the webhook has settled it', (
    tester,
  ) async {
    final client = _FakeClient(
      statuses: [
        PaymentStatus.pending,
        PaymentStatus.pending,
        PaymentStatus.succeeded,
      ],
    );
    final controller = PaymentController(client);

    controller.checkPayment('pi_1');
    await tester.pump(_wait);

    expect(controller.payment?.status, PaymentStatus.succeeded);
    expect(controller.error, isNull);
    expect(client.checks, 3);
  });

  testWidgets('a payment that cannot be checked reports the error', (
    tester,
  ) async {
    final controller = PaymentController(_FakeClient(statuses: []));

    controller.checkPayment('pi_1');
    await tester.pump(_wait);

    expect(controller.payment, isNull);
    expect(controller.error.toString(), 'Exception: offline');
  });

  testWidgets('disposing during the webhook wait throws nothing', (
    tester,
  ) async {
    final controller = PaymentController(
      _FakeClient(statuses: [PaymentStatus.pending, PaymentStatus.succeeded]),
    );

    final checking = controller.checkPayment('pi_1');
    controller.dispose();
    await tester.pump(_wait);

    await expectLater(checking, completes);
  });
}
