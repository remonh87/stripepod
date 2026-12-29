import 'dart:convert';

import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';
import 'package:stripepod_server/src/generated/protocol.dart';
import 'package:stripepod_server/src/pay_endpoint.dart';
import 'package:stripepod_server/src/stripe/stripe_api_client.dart';

class SubscriptionEndpoint extends Endpoint {
  SubscriptionEndpoint({StripeApiClient? stripeApiClient})
    : _stripeApiClient = stripeApiClient;

  final StripeApiClient? _stripeApiClient;

  @override
  bool get requireLogin => true;

  /// The active recurring prices in the Stripe account. Prices without a
  /// fixed amount, such as tiered ones, are left out.
  Future<List<SubscriptionPlan>> listPlans(Session session) async {
    final stripeApiClient = _stripeApiClient ?? session.stripeApiClient;
    final response = await stripeApiClient.listRecurringPrices();
    final prices = jsonDecode(response.body)['data'] as List<dynamic>;

    return [
      for (final price in prices)
        if (price['unit_amount'] != null && price['product']['active'] == true)
          SubscriptionPlan(
            priceId: price['id'] as String,
            name: price['product']['name'] as String,
            unitAmount: price['unit_amount'] as int,
            currency: price['currency'] as String,
            interval: price['recurring']['interval'] as String,
            intervalCount: price['recurring']['interval_count'] as int,
          ),
    ];
  }

  /// Creates an incomplete subscription to [priceId] and returns the client
  /// secret of its first invoice. The app confirms the payment with it.
  Future<String> subscribe(Session session, String priceId) async {
    final stripeApiClient = _stripeApiClient ?? session.stripeApiClient;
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

    // The app sends the price, so only the plans it was offered are accepted.
    final plans = await listPlans(session);
    if (!plans.any((plan) => plan.priceId == priceId)) {
      throw ApiException(400, 'Unknown plan');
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
        stripePriceId: priceId,
        createdAt: DateTime.now(),
      ),
    );

    return json['latest_invoice']['confirmation_secret']['client_secret']
        as String;
  }

  /// Cancels the signed-in user's subscription at the end of its period and
  /// returns it as stored.
  Future<Subscription> cancel(Session session) async {
    final stripeApiClient = _stripeApiClient ?? session.stripeApiClient;
    final subscription = await getSubscription(session);
    if (subscription == null ||
        !{'active', 'past_due'}.contains(subscription.status)) {
      throw ApiException(404, 'No subscription to cancel');
    }

    final response = await stripeApiClient.cancelSubscriptionAtPeriodEnd(
      subscription.stripeSubscriptionId,
    );
    // Stored now so the app shows it before the webhook arrives.
    return Subscription.db.updateRow(
      session,
      subscription.copyWith(
        cancelAtPeriodEnd:
            jsonDecode(response.body)['cancel_at_period_end'] as bool,
      ),
    );
  }

  /// Moves the signed-in user's active subscription to the more expensive
  /// [priceId] with the same billing interval and currency. The prorated
  /// difference is charged at once; the plan only changes once it is paid.
  ///
  /// Returns null when it was paid, or the client secret of the payment when
  /// the bank asks for 3-D Secure. The app confirms it, and the webhook then
  /// stores the new price.
  Future<String?> upgrade(Session session, String priceId) async {
    final stripeApiClient = _stripeApiClient ?? session.stripeApiClient;
    final subscription = await getSubscription(session);
    if (subscription == null ||
        subscription.status != 'active' ||
        subscription.cancelAtPeriodEnd) {
      throw ApiException(409, 'No subscription to upgrade');
    }

    // The app sends the price, so only the plans it was offered are accepted.
    final plans = await listPlans(session);
    final current = plans
        .where((plan) => plan.priceId == subscription.stripePriceId)
        .firstOrNull;
    final target = plans.where((plan) => plan.priceId == priceId).firstOrNull;
    if (current == null ||
        target == null ||
        target.unitAmount <= current.unitAmount ||
        target.interval != current.interval ||
        target.intervalCount != current.intervalCount ||
        target.currency != current.currency) {
      throw ApiException(400, 'Not an upgrade');
    }

    final stripeSubscription = jsonDecode(
      (await stripeApiClient.getSubscription(
        subscription.stripeSubscriptionId,
      )).body,
    );
    final response = await stripeApiClient.upgradeSubscriptionItem(
      subscriptionId: subscription.stripeSubscriptionId,
      itemId: stripeSubscription['items']['data'][0]['id'] as String,
      priceId: priceId,
    );
    final json = jsonDecode(response.body);
    // When the payment did not go through, Stripe still returns the old price.
    await Subscription.db.updateRow(
      session,
      subscription.copyWith(
        stripePriceId: json['items']['data'][0]['price']['id'] as String,
      ),
    );
    if (json['pending_update'] == null) return null;

    final invoice = jsonDecode(
      (await stripeApiClient.getInvoice(json['latest_invoice'] as String)).body,
    );
    final paymentIntent =
        invoice['payments']['data'][0]['payment']['payment_intent'];
    if (paymentIntent['status'] == 'requires_action') {
      return invoice['confirmation_secret']['client_secret'] as String;
    }
    throw ApiException(402, 'Payment failed');
  }

  /// The last four digits of the card the signed-in user's subscription is
  /// charged to, or null when it has no card yet, or is paid another way.
  Future<String?> getCardLast4(Session session) async {
    final stripeApiClient = _stripeApiClient ?? session.stripeApiClient;
    final subscription = await getSubscription(session);
    if (subscription == null) return null;

    final response = await stripeApiClient.getSubscriptionPaymentMethod(
      subscription.stripeSubscriptionId,
    );
    return jsonDecode(
          response.body,
        )['default_payment_method']?['card']?['last4']
        as String?;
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
