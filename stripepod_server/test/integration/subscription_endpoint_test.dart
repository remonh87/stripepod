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

    final endpoint = SubscriptionEndpoint(
      priceId: 'price_test',
      stripeApiClient: StripeApiClient(
        apiUrl: 'https://api.stripe.com',
        stripeServerKey: 'sk_test_mock_key',
        httpClient: MockClient((request) async {
          requestedPaths.add(request.url.path);
          return http.Response(
            jsonEncode(
              request.url.path == '/v1/customers'
                  ? {'id': 'cus_new'}
                  : {
                      'id': 'sub_new',
                      'status': 'incomplete',
                      'latest_invoice': {
                        'confirmation_secret': {
                          'client_secret': 'pi_1_secret_2',
                        },
                      },
                    },
            ),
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

    test('when subscribing then stores it and returns the secret', () async {
      final secret = await endpoint.subscribe(userSession.build());

      final stored = await endpoint.getSubscription(userSession.build());
      expect(secret, 'pi_1_secret_2');
      expect(stored!.stripeSubscriptionId, 'sub_new');
      expect(stored.stripeCustomerId, 'cus_new');
      expect(stored.status, 'incomplete');
    });

    test('when subscribing again then reuses the customer', () async {
      await insert(userId, 'canceled');

      await endpoint.subscribe(userSession.build());

      expect(requestedPaths, ['/v1/subscriptions']);
    });

    for (final status in ['active', 'past_due']) {
      test(
        'when a subscription is $status then subscribe is refused',
        () async {
          await insert(userId, status);

          await expectLater(
            endpoint.subscribe(userSession.build()),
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

    test('when not signed in then access is rejected', () async {
      await expectLater(
        endpoints.subscription.subscribe(sessionBuilder),
        throwsA(isA<ServerpodUnauthenticatedException>()),
      );
    });
  });
}
