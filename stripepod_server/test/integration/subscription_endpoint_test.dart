import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:serverpod/serverpod.dart';
import 'package:stripepod_server/src/generated/protocol.dart';
import 'package:stripepod_server/src/pay_endpoint.dart';
import 'package:stripepod_server/src/stripe/stripe_api_client.dart';
import 'package:stripepod_server/src/subscription_endpoint.dart';
import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Given Subscription endpoint', (sessionBuilder, endpoints) {
    final userId = const Uuid().v7obj();
    final requestedPaths = <String>[];

    late TestSessionBuilder userSession;

    Map<String, dynamic> price(
      String id, {
      int? unitAmount = 1000,
      bool productActive = true,
    }) => {
      'id': id,
      'unit_amount': unitAmount,
      'currency': 'usd',
      'recurring': {'interval': 'month', 'interval_count': 1},
      'product': {'name': 'Monthly', 'active': productActive},
    };

    final endpoint = SubscriptionEndpoint(
      stripeApiClient: StripeApiClient(
        apiUrl: 'https://api.stripe.com',
        stripeServerKey: 'sk_test_mock_key',
        httpClient: MockClient((request) async {
          requestedPaths.add(request.url.path);
          return http.Response(
            jsonEncode(switch (request.url.path) {
              '/v1/prices' => {
                'data': [
                  price('price_test'),
                  price('price_tiered', unitAmount: null),
                  price('price_archived', productActive: false),
                ],
              },
              '/v1/customers' => {'id': 'cus_new'},
              '/v1/subscriptions/sub_old' => {
                'id': 'sub_old',
                'cancel_at_period_end':
                    request.bodyFields['cancel_at_period_end'] == 'true',
              },
              _ => {
                'id': 'sub_new',
                'status': 'incomplete',
                'latest_invoice': {
                  'confirmation_secret': {
                    'client_secret': 'pi_1_secret_2',
                  },
                },
              },
            }),
            200,
            request: request,
          );
        }),
      ),
    );

    Future<void> insert(UuidValue owner, String status) async {
      await Subscription.db.insertRow(
        sessionBuilder.build(),
        Subscription(
          userId: owner,
          stripeCustomerId: 'cus_old',
          stripeSubscriptionId: 'sub_old',
          status: status,
          createdAt: DateTime.now(),
        ),
      );
    }

    setUp(() {
      requestedPaths.clear();
      userSession = sessionBuilder.copyWith(
        authentication: AuthenticationOverride.authenticationInfo(
          userId.uuid,
          {},
        ),
      );
    });

    test('when listing plans then returns fixed-price active ones', () async {
      final plans = await endpoint.listPlans(userSession.build());

      expect(plans.map((plan) => plan.toJson()), [
        SubscriptionPlan(
          priceId: 'price_test',
          name: 'Monthly',
          unitAmount: 1000,
          currency: 'usd',
          interval: 'month',
          intervalCount: 1,
        ).toJson(),
      ]);
    });

    for (final priceId in ['price_unknown', 'price_tiered', 'price_archived']) {
      test('when subscribing to $priceId then it is refused', () async {
        await expectLater(
          endpoint.subscribe(userSession.build(), priceId),
          throwsA(ApiException(400, 'Unknown plan')),
        );
        expect(requestedPaths, ['/v1/prices']);
      });
    }

    test('when subscribing then stores it and returns the secret', () async {
      final secret = await endpoint.subscribe(
        userSession.build(),
        'price_test',
      );

      final stored = await endpoint.getSubscription(userSession.build());
      expect(secret, 'pi_1_secret_2');
      expect(stored!.stripeSubscriptionId, 'sub_new');
      expect(stored.stripeCustomerId, 'cus_new');
      expect(stored.status, 'incomplete');
      expect(stored.stripePriceId, 'price_test');
    });

    test('when subscribing again then reuses the customer', () async {
      await insert(userId, 'canceled');

      await endpoint.subscribe(userSession.build(), 'price_test');

      expect(requestedPaths, ['/v1/prices', '/v1/subscriptions']);
    });

    for (final status in ['active', 'past_due']) {
      test(
        'when a subscription is $status then subscribe is refused',
        () async {
          await insert(userId, status);

          await expectLater(
            endpoint.subscribe(userSession.build(), 'price_test'),
            throwsA(ApiException(409, 'You already have a subscription')),
          );
          expect(requestedPaths, isEmpty);
        },
      );
    }

    test("when only another user subscribed then returns null", () async {
      await insert(const Uuid().v7obj(), 'active');

      expect(await endpoint.getSubscription(userSession.build()), isNull);
    });

    test('when cancelling then it is cancelled at period end', () async {
      await insert(userId, 'active');

      final cancelled = await endpoint.cancel(userSession.build());

      final stored = await endpoint.getSubscription(userSession.build());
      expect(cancelled.cancelAtPeriodEnd, isTrue);
      expect(stored!.cancelAtPeriodEnd, isTrue);
      expect(requestedPaths, ['/v1/subscriptions/sub_old']);
    });

    for (final (description, owner, status) in [
      ('without a subscription', null, null),
      ('when only another user subscribed', const Uuid().v7obj(), 'active'),
      ('when it is already canceled', userId, 'canceled'),
    ]) {
      test('$description then cancel is refused', () async {
        if (owner != null) await insert(owner, status!);

        await expectLater(
          endpoint.cancel(userSession.build()),
          throwsA(ApiException(404, 'No subscription to cancel')),
        );
        expect(requestedPaths, isEmpty);
      });
    }

    test('when not signed in then access is rejected', () async {
      await expectLater(
        endpoints.subscription.subscribe(sessionBuilder, 'price_test'),
        throwsA(isA<ServerpodUnauthenticatedException>()),
      );
    });
  });
}
