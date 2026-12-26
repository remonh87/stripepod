import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:serverpod/serverpod.dart';
import 'package:stripepod_server/src/generated/protocol.dart';
import 'package:stripepod_server/src/stripe/stripe_api_client.dart';
import 'package:stripepod_server/src/stripe/stripe_model.dart';
import 'package:stripepod_server/src/stripe/stripe_webhook_functions.dart';
import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod(
    'Given checkPaymentIntentAndUpdateStatus',
    (sessionBuilder, endpoints) {
      test(
        'when payment exists and status is succeeded then updates payment status',
        () async {
          // Arrange: Create a payment in the database
          final payment = await Payment.db.insertRow(
            sessionBuilder.build(),
            Payment(
              stripeId: 'pi_test_123456789',
              amount: 10000,
              currency: 'usd',
              status: PaymentStatus.pending,
              createdAt: DateTime.now(),
            ),
          );

          // Mock HTTP client to return succeeded status
          final mockHttpClient = MockClient((request) async {
            return http.Response(
              jsonEncode({
                'id': 'pi_test_123456789',
                'object': 'payment_intent',
                'amount': 10000,
                'currency': 'usd',
                'status': 'succeeded',
              }),
              200,
              request: request,
            );
          });

          final mockStripeClient = StripeApiClient(
            apiUrl: 'https://api.stripe.com',
            stripeServerKey: 'sk_test_mock_key',
            httpClient: mockHttpClient,
          );

          // Act: Call the function
          await checkPaymentIntentAndUpdateStatus(
            session: sessionBuilder.build(),
            paymentIntentId: 'pi_test_123456789',
            stripeApiClient: mockStripeClient,
          );

          // Assert: Verify payment status was updated
          final updatedPayment = await Payment.db.findById(
            sessionBuilder.build(),
            payment.id!,
          );

          expect(updatedPayment, isNotNull);
          expect(updatedPayment!.status, PaymentStatus.succeeded);
          expect(updatedPayment.stripeId, 'pi_test_123456789');
          expect(updatedPayment.amount, 10000);
        },
      );

      test(
        'when payment does not exist then throws StripeApiException',
        () async {
          // Mock HTTP client to return a valid response
          final mockHttpClient = MockClient((request) async {
            return http.Response(
              jsonEncode({
                'id': 'pi_nonexistent',
                'object': 'payment_intent',
                'amount': 5000,
                'currency': 'usd',
                'status': 'succeeded',
              }),
              200,
              request: request,
            );
          });

          final mockStripeClient = StripeApiClient(
            apiUrl: 'https://api.stripe.com',
            stripeServerKey: 'sk_test_mock_key',
            httpClient: mockHttpClient,
          );

          // Act & Assert: Expect exception to be thrown
          expect(
            () async => await checkPaymentIntentAndUpdateStatus(
              session: sessionBuilder.build(),
              paymentIntentId: 'pi_nonexistent',
              stripeApiClient: mockStripeClient,
            ),
            throwsA(
              isA<StripeApiException>().having(
                (e) => e.message,
                'message',
                'Payment not found',
              ),
            ),
          );
        },
      );
    },
  );

  withServerpod('Given handleStripeEvent', (sessionBuilder, endpoints) {
    Future<void> handle(String type, String stripeStatus) => handleStripeEvent(
      session: sessionBuilder.build(),
      type: type,
      object: {'id': 'pi_event'},
      stripeApiClient: StripeApiClient(
        apiUrl: 'https://api.stripe.com',
        stripeServerKey: 'sk_test_mock_key',
        httpClient: MockClient(
          (request) async => http.Response(
            jsonEncode({'id': 'pi_event', 'status': stripeStatus}),
            200,
            request: request,
          ),
        ),
      ),
    );

    for (final (type, stripeStatus, expected) in [
      ('payment_intent.succeeded', 'succeeded', PaymentStatus.succeeded),
      (
        'payment_intent.payment_failed',
        'requires_payment_method',
        PaymentStatus.failed,
      ),
      ('payment_intent.failed', 'canceled', PaymentStatus.pending),
    ]) {
      test('when $type arrives then payment is ${expected.name}', () async {
        final payment = await Payment.db.insertRow(
          sessionBuilder.build(),
          Payment(
            stripeId: 'pi_event',
            amount: 10000,
            currency: 'usd',
            status: PaymentStatus.pending,
            createdAt: DateTime.now(),
          ),
        );

        await handle(type, stripeStatus);

        final updated = await Payment.db.findById(
          sessionBuilder.build(),
          payment.id!,
        );
        expect(updated!.status, expected);
      });
    }

    Map<String, dynamic> invoice(String subscriptionId) => {
      'parent': {
        'subscription_details': {'subscription': subscriptionId},
      },
    };

    Future<Subscription> deliver(
      String type,
      Map<String, dynamic> object, {
      required String stripeStatus,
      int times = 1,
    }) async {
      final session = sessionBuilder.build();
      final subscription = await Subscription.db.insertRow(
        session,
        Subscription(
          userId: const Uuid().v7obj(),
          stripeCustomerId: 'cus_1',
          stripeSubscriptionId: 'sub_1',
          status: 'incomplete',
          createdAt: DateTime.now(),
        ),
      );

      for (var i = 0; i < times; i++) {
        await handleStripeEvent(
          session: session,
          type: type,
          object: object,
          stripeApiClient: StripeApiClient(
            apiUrl: 'https://api.stripe.com',
            stripeServerKey: 'sk_test_mock_key',
            httpClient: MockClient(
              (request) async => http.Response(
                jsonEncode({
                  'status': stripeStatus,
                  'cancel_at_period_end': true,
                  'items': {
                    'data': [
                      {
                        'current_period_end': 1800000000,
                        'price': {'id': 'price_pro'},
                      },
                    ],
                  },
                }),
                200,
                request: request,
              ),
            ),
          ),
        );
      }

      return (await Subscription.db.findById(session, subscription.id!))!;
    }

    for (final (type, object, stripeStatus) in [
      ('invoice.paid', invoice('sub_1'), 'active'),
      ('invoice.payment_failed', invoice('sub_1'), 'past_due'),
      ('customer.subscription.updated', {'id': 'sub_1'}, 'unpaid'),
      ('customer.subscription.deleted', {'id': 'sub_1'}, 'canceled'),
      (
        'customer.subscription.pending_update_applied',
        {'id': 'sub_1'},
        'active',
      ),
      (
        'customer.subscription.pending_update_expired',
        {'id': 'sub_1'},
        'active',
      ),
    ]) {
      test('when $type arrives twice then subscription is synced', () async {
        final subscription = await deliver(
          type,
          object,
          stripeStatus: stripeStatus,
          times: 2,
        );

        expect(subscription.status, stripeStatus);
        expect(subscription.stripePriceId, 'price_pro');
        expect(subscription.cancelAtPeriodEnd, isTrue);
        expect(
          subscription.currentPeriodEnd,
          DateTime.utc(2027, 1, 15, 8),
        );
      });
    }

    test('when the subscription is unknown then it is skipped', () async {
      final subscription = await deliver(
        'customer.subscription.updated',
        {'id': 'sub_unknown'},
        stripeStatus: 'active',
      );

      expect(subscription.status, 'incomplete');
    });

    test('when the intent has no payment row then it is skipped', () async {
      await expectLater(
        handle('payment_intent.succeeded', 'succeeded'),
        completes,
      );
    });
  });
}
