import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:serverpod/serverpod.dart';
import 'package:stripepod_server/src/stripe/stripe_api_client.dart';
import 'package:stripepod_server/src/stripe/stripe_model.dart';
import 'package:test/test.dart';

void main() {
  group('StripeApiClient', () {
    const testApiUrl = 'https://api.stripe.com';
    const testStripeKey = 'sk_test_123456789';

    group('createPaymentIntent', () {
      test(
        'It successfully creates payment intent with 200 response',
        () async {
          final mockClient = MockClient((request) async {
            expect(request.url.toString(), '$testApiUrl/v1/payment_intents');
            expect(request.method, 'POST');
            expect(
              request.headers['Authorization'],
              'Bearer $testStripeKey',
            );
            expect(request.bodyFields['amount'], '2000');
            expect(request.bodyFields['currency'], 'usd');

            return http.Response(
              '{"id": "pi_123", "amount": 2000, "currency": "usd"}',
              200,
              request: request,
            );
          });

          final client = StripeApiClient(
            apiUrl: testApiUrl,
            stripeServerKey: testStripeKey,
            httpClient: mockClient,
          );

          final response = await client.createPaymentIntent(2000);

          expect(response.statusCode, 200);
          expect(
            response.body,
            contains('pi_123'),
          );
        },
      );

      test(
        'It throws StripeApiException with Stripe\'s error on non-200 status code',
        () async {
          final mockClient = MockClient((request) async {
            return http.Response(
              '{"error": {"message": "Invalid API key"}}',
              401,
              request: request,
            );
          });

          final client = StripeApiClient(
            apiUrl: testApiUrl,
            stripeServerKey: testStripeKey,
            httpClient: mockClient,
          );

          expect(
            () => client.createPaymentIntent(2000),
            throwsA(
              isA<StripeApiException>().having(
                (e) => e.toString(),
                'toString',
                'StripeApiException: POST $testApiUrl/v1/payment_intents failed '
                    'with 401: {"error": {"message": "Invalid API key"}}',
              ),
            ),
          );
        },
      );

      test('throws StripeApiException on network error', () async {
        final mockClient = MockClient((request) async {
          throw http.ClientException('Network error');
        });

        final client = StripeApiClient(
          apiUrl: testApiUrl,
          stripeServerKey: testStripeKey,
          httpClient: mockClient,
        );

        expect(
          () => client.createPaymentIntent(2000),
          throwsA(
            isA<StripeApiException>()
                .having(
                  (e) => e.message,
                  'message',
                  'Failed to execute request',
                )
                .having(
                  (e) => e.toString(),
                  'toString',
                  contains('Network error'),
                ),
          ),
        );
      });
    });
  });

  group('StripeApiClient subscriptions', () {
    for (final (name, call, method, path, version, body) in [
      (
        'createCustomer',
        (StripeApiClient client) => client.createCustomer('user-1'),
        'POST',
        '/v1/customers',
        null,
        {'metadata[userId]': 'user-1'},
      ),
      (
        'createSubscription',
        (StripeApiClient client) =>
            client.createSubscription(customerId: 'cus_1', priceId: 'price_1'),
        'POST',
        '/v1/subscriptions',
        '2025-06-30.basil',
        {
          'customer': 'cus_1',
          'items[0][price]': 'price_1',
          'payment_behavior': 'default_incomplete',
          'payment_settings[save_default_payment_method]': 'on_subscription',
          'billing_mode[type]': 'flexible',
          'expand[0]': 'latest_invoice.confirmation_secret',
        },
      ),
      (
        'getSubscription',
        (StripeApiClient client) => client.getSubscription('sub_1'),
        'GET',
        '/v1/subscriptions/sub_1',
        '2025-06-30.basil',
        <String, String>{},
      ),
    ]) {
      test('$name sends the expected request', () async {
        late http.Request sent;
        final client = StripeApiClient(
          apiUrl: 'https://api.stripe.com',
          stripeServerKey: 'sk_test_123456789',
          httpClient: MockClient((request) async {
            sent = request;
            return http.Response('{}', 200, request: request);
          }),
        );

        await call(client);

        expect(sent.method, method);
        expect(sent.url.path, path);
        expect(sent.headers['Authorization'], 'Bearer sk_test_123456789');
        expect(sent.headers['Stripe-Version'], version);
        expect(Uri.splitQueryString(sent.body), body);
      });
    }
  });

  test('listRecurringPrices requests active recurring prices', () async {
    late http.Request sent;
    final client = StripeApiClient(
      apiUrl: 'https://api.stripe.com',
      stripeServerKey: 'sk_test_123456789',
      httpClient: MockClient((request) async {
        sent = request;
        return http.Response('{"data": []}', 200, request: request);
      }),
    );

    await client.listRecurringPrices();

    expect(sent.method, 'GET');
    expect(sent.url.path, '/v1/prices');
    expect(sent.url.queryParameters, {
      'active': 'true',
      'type': 'recurring',
      'limit': '100',
      'expand[]': 'data.product',
    });
    expect(sent.headers['Authorization'], 'Bearer sk_test_123456789');
  });

  test('getSubscriptionPaymentMethod expands the payment method', () async {
    late http.Request sent;
    final client = StripeApiClient(
      apiUrl: 'https://api.stripe.com',
      stripeServerKey: 'sk_test_123456789',
      httpClient: MockClient((request) async {
        sent = request;
        return http.Response('{}', 200, request: request);
      }),
    );

    await client.getSubscriptionPaymentMethod('sub_1');

    expect(sent.method, 'GET');
    expect(sent.url.path, '/v1/subscriptions/sub_1');
    expect(sent.url.queryParameters, {'expand[]': 'default_payment_method'});
    expect(sent.headers['Stripe-Version'], '2025-06-30.basil');
  });

  group('StripeSessionExtension', () {
    test('returns StripeApiClient when stripe key is present', () {
      // Arrange
      final session = _MockSession(
        passwords: {'stripeServerKey': 'sk_test_123'},
      );

      // Act
      final client = session.stripeApiClient;

      // Assert
      expect(client, isA<StripeApiClient>());
    });

    test('throws StripeApiException when stripe key is missing', () {
      // Arrange
      final session = _MockSession(passwords: {});

      // Act & Assert
      expect(
        () => session.stripeApiClient,
        throwsA(
          isA<StripeApiException>().having(
            (e) => e.message,
            'message',
            'Stripe server key not found',
          ),
        ),
      );
    });
  });
}

// Mock Session for testing the extension
class _MockSession implements Session {
  _MockSession({required this.passwords});

  @override
  final Map<String, String> passwords;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
