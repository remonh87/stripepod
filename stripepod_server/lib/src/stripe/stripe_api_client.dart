import 'package:http/http.dart' as http;
import 'package:serverpod/serverpod.dart';
import 'package:stripepod_server/src/stripe/stripe_model.dart';

// Subscription responses changed shape in the basil releases, so those requests
// do not rely on the account's default version.
const _subscriptionApiVersion = '2025-06-30.basil';

/// A client for interacting with the Stripe API.
class StripeApiClient {
  /// Creates a new instance of [StripeApiClient].
  StripeApiClient({
    required String apiUrl,
    required String stripeServerKey,
    http.Client? httpClient,
  }) : _apiUrl = apiUrl,
       _stripeServerKey = stripeServerKey,
       _httpClient = httpClient ?? http.Client();

  final String _apiUrl;
  final String _stripeServerKey;
  final http.Client _httpClient;

  Future<http.Response> createPaymentIntent(int priceInCents) async {
    final response = await _executeRequest(
      () => _httpClient.post(
        Uri.parse('$_apiUrl/v1/payment_intents'),
        headers: {
          'Authorization': 'Bearer $_stripeServerKey',
        },
        body: {
          'amount': priceInCents.toString(),
          'currency': 'usd',
          'automatic_payment_methods[enabled]': 'true',
        },
      ),
    );

    return response;
  }

  Future<http.Response> getPaymentIntent(String paymentIntentId) async {
    final response = await _executeRequest(
      () => _httpClient.get(
        Uri.parse('$_apiUrl/v1/payment_intents/$paymentIntentId'),
        headers: {
          'Authorization': 'Bearer $_stripeServerKey',
        },
      ),
    );
    return response;
  }

  Future<http.Response> createCustomer(String userId) {
    return _executeRequest(
      () => _httpClient.post(
        Uri.parse('$_apiUrl/v1/customers'),
        headers: {
          'Authorization': 'Bearer $_stripeServerKey',
        },
        body: {'metadata[userId]': userId},
      ),
    );
  }

  Future<http.Response> createSubscription({
    required String customerId,
    required String priceId,
  }) {
    return _executeRequest(
      () => _httpClient.post(
        Uri.parse('$_apiUrl/v1/subscriptions'),
        headers: {
          'Authorization': 'Bearer $_stripeServerKey',
          'Stripe-Version': _subscriptionApiVersion,
        },
        body: {
          'customer': customerId,
          'items[0][price]': priceId,
          'payment_behavior': 'default_incomplete',
          'payment_settings[save_default_payment_method]': 'on_subscription',
          'billing_mode[type]': 'flexible',
          'expand[0]': 'latest_invoice.confirmation_secret',
        },
      ),
    );
  }

  Future<http.Response> getSubscription(String subscriptionId) {
    return _executeRequest(
      () => _httpClient.get(
        Uri.parse('$_apiUrl/v1/subscriptions/$subscriptionId'),
        headers: {
          'Authorization': 'Bearer $_stripeServerKey',
          'Stripe-Version': _subscriptionApiVersion,
        },
      ),
    );
  }

  Future<http.Response> getSubscriptionPaymentMethod(String subscriptionId) {
    return _executeRequest(
      () => _httpClient.get(
        Uri.parse('$_apiUrl/v1/subscriptions/$subscriptionId').replace(
          queryParameters: {'expand[]': 'default_payment_method'},
        ),
        headers: {
          'Authorization': 'Bearer $_stripeServerKey',
          'Stripe-Version': _subscriptionApiVersion,
        },
      ),
    );
  }

  Future<http.Response> cancelSubscriptionAtPeriodEnd(String subscriptionId) {
    return _executeRequest(
      () => _httpClient.post(
        Uri.parse('$_apiUrl/v1/subscriptions/$subscriptionId'),
        headers: {
          'Authorization': 'Bearer $_stripeServerKey',
          'Stripe-Version': _subscriptionApiVersion,
        },
        body: {'cancel_at_period_end': 'true'},
      ),
    );
  }

  // Stripe keeps the old price until the prorated invoice is paid.
  Future<http.Response> upgradeSubscriptionItem({
    required String subscriptionId,
    required String itemId,
    required String priceId,
  }) {
    return _executeRequest(
      () => _httpClient.post(
        Uri.parse('$_apiUrl/v1/subscriptions/$subscriptionId'),
        headers: {
          'Authorization': 'Bearer $_stripeServerKey',
          'Stripe-Version': _subscriptionApiVersion,
        },
        body: {
          'items[0][id]': itemId,
          'items[0][price]': priceId,
          'proration_behavior': 'always_invoice',
          'payment_behavior': 'pending_if_incomplete',
        },
      ),
    );
  }

  Future<http.Response> getInvoice(String invoiceId) {
    return _executeRequest(
      () => _httpClient.get(
        Uri.parse('$_apiUrl/v1/invoices/$invoiceId').replace(
          queryParameters: {
            'expand[]': [
              'confirmation_secret',
              'payments.data.payment.payment_intent',
            ],
          },
        ),
        headers: {
          'Authorization': 'Bearer $_stripeServerKey',
          'Stripe-Version': _subscriptionApiVersion,
        },
      ),
    );
  }

  Future<http.Response> listRecurringPrices() {
    return _executeRequest(
      () => _httpClient.get(
        Uri.parse('$_apiUrl/v1/prices').replace(
          queryParameters: {
            'active': 'true',
            'type': 'recurring',
            'limit': '100',
            'expand[]': 'data.product',
          },
        ),
        headers: {
          'Authorization': 'Bearer $_stripeServerKey',
        },
      ),
    );
  }

  Future<http.Response> _executeRequest(
    Future<http.Response> Function() executeRequest,
  ) async {
    try {
      final response = await executeRequest();

      if (response.statusCode == 200) {
        return response;
      } else {
        throw StripeApiException(
          message:
              '${response.request?.method} ${response.request?.url} failed '
              'with ${response.statusCode}: ${response.body}',
        );
      }
    } on Exception catch (e) {
      if (e is StripeApiException) {
        rethrow;
      } else {
        throw StripeApiException(
          message: 'Failed to execute request',
          originalException: e,
        );
      }
    }
  }
}

/// Extension to get the stripe api client
extension StripeSessionExtension on Session {
  /// Gets the stripe api client
  StripeApiClient get stripeApiClient {
    if (passwords['stripeServerKey'] == null) {
      throw StripeApiException(
        message: 'Stripe server key not found',
      );
    } else {
      return StripeApiClient(
        stripeServerKey: passwords['stripeServerKey']!,
        apiUrl: 'https://api.stripe.com',
      );
    }
  }
}
