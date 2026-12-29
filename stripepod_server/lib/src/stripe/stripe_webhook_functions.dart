import 'dart:convert';

import 'package:serverpod/serverpod.dart';
import 'package:stripepod_server/src/generated/protocol.dart';
import 'package:stripepod_server/src/stripe/stripe_api_client.dart';
import 'package:stripepod_server/src/stripe/stripe_model.dart';

Future<void> handleStripeEvent({
  required Session session,
  required String type,
  required Map<String, dynamic> object,
  required StripeApiClient stripeApiClient,
}) async {
  switch (type) {
    case 'payment_intent.succeeded':
    case 'payment_intent.payment_failed':
      final paymentIntentId = object['id'] as String;
      // Subscription charges also send these events but have no payment row.
      // Failing on them would make Stripe retry for days.
      final payments = await Payment.db.count(
        session,
        where: (table) => table.stripeId.equals(paymentIntentId),
      );
      if (payments == 0) return;
      await checkPaymentIntentAndUpdateStatus(
        session: session,
        paymentIntentId: paymentIntentId,
        stripeApiClient: stripeApiClient,
      );
    case 'invoice.paid':
    case 'invoice.payment_failed':
      final subscriptionId =
          object['parent']?['subscription_details']?['subscription'] as String?;
      if (subscriptionId == null) return;
      await _syncSubscription(session, subscriptionId, stripeApiClient);
    case 'customer.subscription.updated':
    case 'customer.subscription.deleted':
    case 'customer.subscription.pending_update_applied':
    case 'customer.subscription.pending_update_expired':
      await _syncSubscription(
        session,
        object['id'] as String,
        stripeApiClient,
      );
  }
}

// Reads the current state from Stripe instead of the event, so duplicate and
// out-of-order events are harmless.
Future<void> _syncSubscription(
  Session session,
  String subscriptionId,
  StripeApiClient stripeApiClient,
) async {
  final subscription = await Subscription.db.findFirstRow(
    session,
    where: (table) => table.stripeSubscriptionId.equals(subscriptionId),
  );
  if (subscription == null) return;

  final response = await stripeApiClient.getSubscription(subscriptionId);
  final json = jsonDecode(response.body);
  final item = json['items']['data'][0];
  await Subscription.db.updateRow(
    session,
    subscription.copyWith(
      status: json['status'] as String,
      stripePriceId: item['price']['id'] as String,
      cancelAtPeriodEnd: json['cancel_at_period_end'] as bool,
      currentPeriodEnd: DateTime.fromMillisecondsSinceEpoch(
        (item['current_period_end'] as int) * 1000,
        isUtc: true,
      ),
    ),
  );
}

// When a webhook comes in we cannot rely on its payload. Stripe always
// recommends checking the data through the api.
Future<void> checkPaymentIntentAndUpdateStatus({
  required Session session,
  required String paymentIntentId,
  required StripeApiClient stripeApiClient,
}) async {
  try {
    final response = await stripeApiClient.getPaymentIntent(paymentIntentId);
    final json = jsonDecode(response.body);
    final status = (json['status'] as String).toPaymentStatus();
    final payment = await Payment.db.findFirstRow(
      session,
      where: (table) => table.stripeId.equals(paymentIntentId),
    );
    if (payment == null) {
      throw StripeApiException(message: 'Payment not found');
    }
    await Payment.db.updateRow(session, payment.copyWith(status: status));
  } on Exception catch (e) {
    if (e is StripeApiException) {
      rethrow;
    }
    throw StripeApiException(message: 'Failed to update payment $e');
  }
}

extension PaymentStatusX on String? {
  PaymentStatus toPaymentStatus() {
    switch (this) {
      case 'succeeded':
        return PaymentStatus.succeeded;
      case 'processing':
        return PaymentStatus.pending;
      case 'canceled':
        return PaymentStatus.canceled;
      case 'failed':
      case 'requires_action':
      case 'requires_confirmation':
      case 'requires_capture':
      case 'requires_payment_method':
        return PaymentStatus.failed;
      default:
        throw Exception(
          'Value "$this" cannot be converted to "PaymentStatus"',
        );
    }
  }
}
