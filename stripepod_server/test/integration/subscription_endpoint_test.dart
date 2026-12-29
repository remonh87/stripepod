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
    Map<String, String>? upgradeRequest;
    // The status of the upgrade's payment, or null when it is paid at once.
    String? upgradePaymentStatus;
    Map<String, List<String>>? invoiceQuery;

    late TestSessionBuilder userSession;

    Map<String, dynamic> price(
      String id, {
      int? unitAmount = 1000,
      String currency = 'usd',
      String interval = 'month',
      bool productActive = true,
    }) => {
      'id': id,
      'unit_amount': unitAmount,
      'currency': currency,
      'recurring': {'interval': interval, 'interval_count': 1},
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
                  price('price_cheap', unitAmount: 500),
                  price('price_same'),
                  price('price_pro', unitAmount: 2500),
                  price('price_yearly', unitAmount: 2500, interval: 'year'),
                  price('price_eur', unitAmount: 2500, currency: 'eur'),
                ],
              },
              '/v1/customers' => {'id': 'cus_new'},
              '/v1/subscriptions/sub_old' when request.method == 'GET' => {
                'id': 'sub_old',
                'default_payment_method': {
                  'card': {'last4': '4242'},
                },
                'items': {
                  'data': [
                    {
                      'id': 'si_1',
                      'price': {'id': 'price_test'},
                    },
                  ],
                },
              },
              '/v1/subscriptions/sub_old'
                  when request.bodyFields.containsKey('items[0][price]') =>
                () {
                  upgradeRequest = request.bodyFields;
                  return {
                    'id': 'sub_old',
                    'items': {
                      'data': [
                        {
                          'id': 'si_1',
                          'price': {
                            'id': upgradePaymentStatus != null
                                ? 'price_test'
                                : request.bodyFields['items[0][price]'],
                          },
                        },
                      ],
                    },
                    'latest_invoice': 'in_upgrade',
                    'pending_update': upgradePaymentStatus != null
                        ? {'expires_at': 1800000000}
                        : null,
                  };
                }(),
              '/v1/invoices/in_upgrade' => () {
                invoiceQuery = request.url.queryParametersAll;
                return {
                  'confirmation_secret': {'client_secret': 'pi_up_secret_1'},
                  'payments': {
                    'data': [
                      {
                        'payment': {
                          'payment_intent': {'status': upgradePaymentStatus},
                        },
                      },
                    ],
                  },
                };
              }(),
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

    Future<void> insert(
      UuidValue owner,
      String status, {
      String? priceId,
      bool cancelAtPeriodEnd = false,
    }) async {
      await Subscription.db.insertRow(
        sessionBuilder.build(),
        Subscription(
          userId: owner,
          stripeCustomerId: 'cus_old',
          stripeSubscriptionId: 'sub_old',
          status: status,
          stripePriceId: priceId,
          cancelAtPeriodEnd: cancelAtPeriodEnd,
          createdAt: DateTime.now(),
        ),
      );
    }

    setUp(() {
      requestedPaths.clear();
      upgradeRequest = null;
      upgradePaymentStatus = null;
      invoiceQuery = null;
      userSession = sessionBuilder.copyWith(
        authentication: AuthenticationOverride.authenticationInfo(
          userId.uuid,
          {},
        ),
      );
    });

    test('when listing plans then returns fixed-price active ones', () async {
      final plans = await endpoint.listPlans(userSession.build());

      expect(plans.map((plan) => plan.priceId), [
        'price_test',
        'price_cheap',
        'price_same',
        'price_pro',
        'price_yearly',
        'price_eur',
      ]);
      expect(
        plans.first.toJson(),
        SubscriptionPlan(
          priceId: 'price_test',
          name: 'Monthly',
          unitAmount: 1000,
          currency: 'usd',
          interval: 'month',
          intervalCount: 1,
        ).toJson(),
      );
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

    test('when upgrading then the price changes and is stored', () async {
      await insert(userId, 'active', priceId: 'price_test');

      final secret = await endpoint.upgrade(userSession.build(), 'price_pro');

      final stored = await endpoint.getSubscription(userSession.build());
      expect(secret, isNull);
      expect(stored!.stripePriceId, 'price_pro');
      expect(upgradeRequest, {
        'items[0][id]': 'si_1',
        'items[0][price]': 'price_pro',
        'proration_behavior': 'always_invoice',
        'payment_behavior': 'pending_if_incomplete',
      });
    });

    test('when the upgrade payment fails then the price is kept', () async {
      await insert(userId, 'active', priceId: 'price_test');
      upgradePaymentStatus = 'requires_payment_method';

      await expectLater(
        endpoint.upgrade(userSession.build(), 'price_pro'),
        throwsA(ApiException(402, 'Payment failed')),
      );

      final stored = await endpoint.getSubscription(userSession.build());
      expect(stored!.stripePriceId, 'price_test');
    });

    test(
      'when the upgrade payment needs 3-D Secure then returns its secret',
      () async {
        await insert(userId, 'active', priceId: 'price_test');
        upgradePaymentStatus = 'requires_action';

        final secret = await endpoint.upgrade(userSession.build(), 'price_pro');

        final stored = await endpoint.getSubscription(userSession.build());
        expect(secret, 'pi_up_secret_1');
        expect(stored!.stripePriceId, 'price_test');
        expect(invoiceQuery, {
          'expand[]': [
            'confirmation_secret',
            'payments.data.payment.payment_intent',
          ],
        });
      },
    );

    final notAnUpgrade = ApiException(400, 'Not an upgrade');
    final notUpgradable = ApiException(409, 'No subscription to upgrade');
    for (final (description, status, cancel, priceId, error) in [
      ('a cheaper plan', 'active', false, 'price_cheap', notAnUpgrade),
      ('an equal plan', 'active', false, 'price_same', notAnUpgrade),
      ('another interval', 'active', false, 'price_yearly', notAnUpgrade),
      ('another currency', 'active', false, 'price_eur', notAnUpgrade),
      ('an unknown price', 'active', false, 'price_unknown', notAnUpgrade),
      (
        'a past due subscription',
        'past_due',
        false,
        'price_pro',
        notUpgradable,
      ),
      ('a pending cancel', 'active', true, 'price_pro', notUpgradable),
    ]) {
      test('when upgrading $description then it is refused', () async {
        await insert(
          userId,
          status,
          priceId: 'price_test',
          cancelAtPeriodEnd: cancel,
        );

        await expectLater(
          endpoint.upgrade(userSession.build(), priceId),
          throwsA(error),
        );
        expect(upgradeRequest, isNull);
      });
    }

    test('when getting the card then returns its last four digits', () async {
      await insert(userId, 'active');

      final last4 = await endpoint.getCardLast4(userSession.build());

      expect(last4, '4242');
      expect(requestedPaths, ['/v1/subscriptions/sub_old']);
    });

    test('without a subscription then there is no card', () async {
      final last4 = await endpoint.getCardLast4(userSession.build());

      expect(last4, isNull);
      expect(requestedPaths, isEmpty);
    });

    test('when not signed in then access is rejected', () async {
      await expectLater(
        endpoints.subscription.subscribe(sessionBuilder, 'price_test'),
        throwsA(isA<ServerpodUnauthenticatedException>()),
      );
    });
  });
}
