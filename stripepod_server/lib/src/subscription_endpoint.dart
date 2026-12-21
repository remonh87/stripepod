import 'dart:convert';

import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';
import 'package:stripepod_server/src/generated/protocol.dart';
import 'package:stripepod_server/src/pay_endpoint.dart';
import 'package:stripepod_server/src/stripe/stripe_api_client.dart';

class SubscriptionEndpoint extends Endpoint {
  SubscriptionEndpoint({StripeApiClient? stripeApiClient, String? priceId})
    : _stripeApiClient = stripeApiClient,
      _priceId = priceId;

  final StripeApiClient? _stripeApiClient;
  final String? _priceId;

  @override
  bool get requireLogin => true;

  /// Creates an incomplete subscription and returns the client secret of its
  /// first invoice. The app confirms the payment with it.
  Future<String> subscribe(Session session) async {
    final stripeApiClient = _stripeApiClient ?? session.stripeApiClient;
    final priceId = _priceId ?? session.passwords['stripeSubscriptionPriceId'];
    if (priceId == null) {
      throw ApiException(500, 'stripeSubscriptionPriceId is not configured');
    }
    final userId = session.authenticated!.authUserId;

    final blocking = await Subscription.db.count(
      session,
      where: (table) =>
          table.userId.equals(userId) &
          table.status.inSet({'active', 'past_due'}),
    );
    if (blocking > 0) {
      throw ApiException(409, 'You already have a subscription');
    }

    final previous = await getSubscription(session);
    final customerId =
        previous?.stripeCustomerId ??
        jsonDecode(
              (await stripeApiClient.createCustomer(userId.uuid)).body,
            )['id']
            as String;

    final response = await stripeApiClient.createSubscription(
      customerId: customerId,
      priceId: priceId,
    );
    final json = jsonDecode(response.body);

    await Subscription.db.insertRow(
      session,
      Subscription(
        userId: userId,
        stripeCustomerId: customerId,
        stripeSubscriptionId: json['id'] as String,
        status: json['status'] as String,
        createdAt: DateTime.now(),
      ),
    );

    return json['latest_invoice']['confirmation_secret']['client_secret']
        as String;
  }

  /// The signed-in user's latest subscription, or null without one.
  Future<Subscription?> getSubscription(Session session) {
    return Subscription.db.findFirstRow(
      session,
      where: (table) => table.userId.equals(session.authenticated!.authUserId),
      orderBy: (table) => table.createdAt.desc(),
    );
  }
}
