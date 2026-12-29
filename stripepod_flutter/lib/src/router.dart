import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/logic/auth_redirect.dart';
import 'package:stripepod_flutter/src/pages/check_payment_web_page.dart';
import 'package:stripepod_flutter/src/pages/menu_page.dart';
import 'package:stripepod_flutter/src/pages/pay_page.dart';
import 'package:stripepod_flutter/src/pages/pay_page_web.dart';
import 'package:stripepod_flutter/src/pages/sign_in_page.dart';
import 'package:stripepod_flutter/src/pages/subscription_page.dart';

GoRouter createRouter(Client client) {
  return GoRouter(
    debugLogDiagnostics: true,
    refreshListenable: client.auth.authInfoListenable,
    redirect: (context, state) => authRedirect(
      signedIn: client.auth.isAuthenticated,
      location: state.matchedLocation,
    ),
    routes: [
      GoRoute(
        path: signInPath,
        builder: (context, state) => SignInPage(client: client),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) => MenuPage(client: client),
        routes: [
          GoRoute(
            path: 'pay',
            builder: (context, state) =>
                kIsWeb ? PayPageWeb(client: client) : PayPage(client: client),
          ),
          GoRoute(
            path: 'subscription',
            builder: (context, state) => SubscriptionPage(
              client: client,
              redirectStatus: state.uri.queryParameters['redirect_status'],
              upgradeTo: state.uri.queryParameters['upgrade_to'],
            ),
          ),
          GoRoute(
            path: 'check-payment',
            builder: (context, state) {
              final paymentIntentId =
                  state.uri.queryParameters['payment_intent'] ?? '';
              return CheckPaymentWebPage(
                paymentIntentId: paymentIntentId,
                client: client,
              );
            },
          ),
        ],
      ),
    ],
  );
}
