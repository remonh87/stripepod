import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/pages/check_payment_web_page.dart';

class _FakeClient extends Client {
  _FakeClient(this.status) : super('http://localhost:8080/');

  /// The status the server reports; null makes every call fail.
  final PaymentStatus? status;

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async {
    final status = this.status;
    if (status == null) throw Exception('offline');
    return Payment(
          stripeId: 'pi_1',
          amount: 10000,
          currency: 'usd',
          status: status,
          createdAt: DateTime(2026, 12, 26),
        )
        as T;
  }
}

void main() {
  testWidgets('shows how the payment ended', (tester) async {
    const cases = {
      PaymentStatus.succeeded: ('Payment succeeded', '100.00 USD'),
      PaymentStatus.failed: ('Payment failed', 'Try again'),
      PaymentStatus.canceled: ('Payment failed', 'Try again'),
      PaymentStatus.pending: ('Payment still processing', 'Back to home'),
      null: ('Could not check your payment', 'Back to home'),
    };

    for (final MapEntry(key: status, value: (title, detail)) in cases.entries) {
      await tester.pumpWidget(
        MaterialApp(
          home: CheckPaymentWebPage(
            key: UniqueKey(),
            paymentIntentId: 'pi_1',
            client: _FakeClient(status),
          ),
        ),
      );
      expect(find.text('Checking your payment…'), findsOneWidget);

      // Long enough for every retry of a pending or failing call.
      await tester.pump(const Duration(seconds: 10));

      expect(find.text(title), findsOneWidget, reason: '$status');
      expect(find.text(detail), findsOneWidget, reason: '$status');
    }
  });
}
