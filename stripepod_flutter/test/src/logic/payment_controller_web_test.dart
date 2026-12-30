@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/logic/payment_controller.dart';

class _FakeClient extends Client {
  _FakeClient({this.payFails = false}) : super('http://localhost:8080/');

  final bool payFails;

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async {
    if (payFails) throw Exception('offline');
    return StripePaymentInfo(
          paymentIntentId: 'pi_1',
          clientSecret: 'pi_1_secret_2',
        )
        as T;
  }
}

void main() {
  testWidgets('on the web paying hands the client secret to the page', (
    tester,
  ) async {
    final controller = PaymentController(_FakeClient());

    await controller.pay();

    expect(controller.clientSecret, 'pi_1_secret_2');
    expect(controller.stepsDone, 1);
    expect(controller.message, isEmpty);
    expect(controller.loading, isFalse);
  });

  testWidgets('a payment that cannot start reports the failure', (
    tester,
  ) async {
    final controller = PaymentController(_FakeClient(payFails: true));

    await controller.pay();

    expect(controller.clientSecret, isNull);
    expect(controller.stepsDone, 0);
    expect(controller.message, 'Failed to pay: Exception: offline');
    expect(controller.loading, isFalse);
  });

  testWidgets('a payment the form cannot confirm keeps the form', (
    tester,
  ) async {
    final controller = PaymentController(_FakeClient());
    await controller.pay();

    controller.paymentFailed('card declined');

    expect(controller.message, 'Failed to pay: card declined');
    expect(controller.clientSecret, 'pi_1_secret_2');
  });
}
