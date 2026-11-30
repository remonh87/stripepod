import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:serverpod/serverpod.dart';
import 'package:stripepod_server/src/generated/protocol.dart';
import 'package:stripepod_server/src/pay_endpoint.dart';
import 'package:stripepod_server/src/stripe/stripe_api_client.dart';
import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

StripeApiClient _mockStripeClient() {
  final mockHttpClient = MockClient((request) async {
    return http.Response(
      jsonEncode({
        'id': 'pi_test_123456789',
        'object': 'payment_intent',
        'amount': 10000,
        'currency': 'usd',
        'status': 'requires_payment_method',
        'client_secret': 'pi_test_123456789_secret_abc123',
      }),
      200,
      request: request,
    );
  });

  return StripeApiClient(
    apiUrl: 'https://api.stripe.com',
    stripeServerKey: 'sk_test_mock_key',
    httpClient: mockHttpClient,
  );
}

Payment _payment({required String stripeId, required UuidValue userId}) =>
    Payment(
      stripeId: stripeId,
      amount: 5000,
      currency: 'usd',
      status: PaymentStatus.succeeded,
      createdAt: DateTime.now(),
      userId: userId,
    );

void main() {
  withServerpod('Given Pay endpoint', (sessionBuilder, endpoints) {
    final userId = const Uuid().v7obj();
    final otherUserId = const Uuid().v7obj();

    late TestSessionBuilder userSession;

    setUp(() {
      userSession = sessionBuilder.copyWith(
        authentication: AuthenticationOverride.authenticationInfo(
          userId.uuid,
          {},
        ),
      );
    });

    test(
      'when calling `pay` with productId then returns valid payment intent client secret',
      () async {
        final payEndpoint = PayEndpoint(stripeApiClient: _mockStripeClient());

        final result = await payEndpoint.pay(userSession.build(), 1);

        expect(result.paymentIntentId, 'pi_test_123456789');
        expect(result.clientSecret, 'pi_test_123456789_secret_abc123');

        final paymentDb = await Payment.db.findFirstRow(sessionBuilder.build());
        expect(paymentDb, isNotNull);
        expect(paymentDb!.stripeId, 'pi_test_123456789');
        expect(paymentDb.amount, 10000);
        expect(paymentDb.currency, 'usd');
        expect(paymentDb.status, PaymentStatus.pending);
        expect(paymentDb.createdAt, isNotNull);
      },
    );

    test(
      'when calling `pay` as a signed-in user then stores the payment for that user',
      () async {
        final payEndpoint = PayEndpoint(stripeApiClient: _mockStripeClient());

        await payEndpoint.pay(userSession.build(), 1);

        final paymentDb = await Payment.db.findFirstRow(sessionBuilder.build());
        expect(paymentDb!.userId, userId);
      },
    );

    test(
      'when calling `pay` without being signed in then throws ServerpodUnauthenticatedException',
      () async {
        await expectLater(
          () => endpoints.pay.pay(sessionBuilder, 1),
          throwsA(isA<ServerpodUnauthenticatedException>()),
        );
        expect(await Payment.db.count(sessionBuilder.build()), 0);
      },
    );

    test(
      'when calling `getPaymentById` without being signed in then throws ServerpodUnauthenticatedException',
      () async {
        await Payment.db.insertRow(
          sessionBuilder.build(),
          _payment(stripeId: 'pi_test_existing', userId: userId),
        );

        await expectLater(
          () =>
              endpoints.pay.getPaymentById(sessionBuilder, 'pi_test_existing'),
          throwsA(isA<ServerpodUnauthenticatedException>()),
        );
      },
    );

    test(
      'when calling `getPaymentById` with own stripeIntentId then returns payment',
      () async {
        final payment = await Payment.db.insertRow(
          sessionBuilder.build(),
          _payment(stripeId: 'pi_test_existing', userId: userId),
        );

        final result = await endpoints.pay.getPaymentById(
          userSession,
          'pi_test_existing',
        );

        expect(result.id, payment.id);
        expect(result.stripeId, 'pi_test_existing');
        expect(result.amount, 5000);
        expect(result.currency, 'usd');
        expect(result.status, PaymentStatus.succeeded);
        expect(result.userId, userId);
      },
    );

    test(
      'when calling `getPaymentById` with another user\'s stripeIntentId then throws ApiException',
      () async {
        await Payment.db.insertRow(
          sessionBuilder.build(),
          _payment(stripeId: 'pi_test_other_user', userId: otherUserId),
        );

        await expectLater(
          () => PayEndpoint().getPaymentById(
            userSession.build(),
            'pi_test_other_user',
          ),
          throwsA(
            isA<ApiException>().having(
              (e) => e.message,
              'message',
              'Payment not found',
            ),
          ),
        );
      },
    );

    test(
      'when calling `getPaymentById` with non-existent stripeIntentId then throws ApiException',
      () async {
        await expectLater(
          () => PayEndpoint().getPaymentById(
            userSession.build(),
            'pi_nonexistent',
          ),
          throwsA(
            isA<ApiException>().having(
              (e) => e.message,
              'message',
              'Payment not found',
            ),
          ),
        );
      },
    );
  });
}
