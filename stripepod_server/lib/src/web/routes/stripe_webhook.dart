import 'dart:async';
import 'dart:convert';

import 'package:serverpod/serverpod.dart';
import 'package:stripepod_server/src/stripe/stripe_api_client.dart';
import 'package:stripepod_server/src/stripe/stripe_webhook_functions.dart';
import 'package:stripepod_server/src/stripe/stripe_webhook_verifier.dart';

class StripeWebhookRoute extends Route {
  /// Creates a new instance of [StripeWebhookRoute].
  StripeWebhookRoute() : super(methods: {Method.post});

  @override
  Future<Result> handleCall(Session session, Request request) async {
    final rawBody = await utf8.decoder.bind(request.body.read()).join();
    final stripeSignature = request.headers['Stripe-Signature']?.firstOrNull;

    final webhookSecret = session.passwords['stripeWebhookSecret']!;

    if (stripeSignature == null ||
        !verifyStripeSignature(
          payload: rawBody,
          stripeSignatureHeader: stripeSignature,
          secret: webhookSecret,
        )) {
      return Response.unauthorized();
    }
    final payload = jsonDecode(rawBody) as Map<String, dynamic>;

    await handleStripeEvent(
      session: session,
      type: payload['type'] as String,
      object: payload['data']['object'] as Map<String, dynamic>,
      stripeApiClient: session.stripeApiClient,
    );
    return Response.ok();
  }
}
