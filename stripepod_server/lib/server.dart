import 'dart:io';

import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';
import 'package:serverpod_auth_idp_server/providers/email.dart';
import 'package:stripepod_server/src/auth/verification_code_sender.dart';
import 'package:stripepod_server/src/web/routes/root.dart';
import 'package:stripepod_server/src/web/routes/stripe_webhook.dart';

import 'src/generated/endpoints.dart';
import 'src/generated/protocol.dart';

// This is the starting point of your Serverpod server. In most cases, you will
// only need to make additions to this file if you add future calls,  are
// configuring Relic (Serverpod's web-server), or need custom setup work.

void run(List<String> args) async {
  // Initialize Serverpod and connect it with your generated code.
  final pod = Serverpod(args, Protocol(), Endpoints());

  pod.initializeAuthServices(
    tokenManagerBuilders: [JwtConfigFromPasswords()],
    identityProviderBuilders: [
      EmailIdpConfigFromPasswords(
        sendRegistrationVerificationCode:
            (
              session, {
              required email,
              required accountRequestId,
              required verificationCode,
              required transaction,
            }) => logVerificationCode(
              session,
              purpose: 'Registration',
              email: email,
              verificationCode: verificationCode,
            ),
        sendPasswordResetVerificationCode:
            (
              session, {
              required email,
              required passwordResetRequestId,
              required verificationCode,
              required transaction,
            }) => logVerificationCode(
              session,
              purpose: 'Password reset',
              email: email,
              verificationCode: verificationCode,
            ),
      ),
    ],
  );

  // Setup a default page at the web root.
  pod.webServer.addRoute(RootRoute(), '/');
  pod.webServer.addRoute(RootRoute(), '/index.html');
  pod.webServer.addRoute(StripeWebhookRoute(), '/webhook');

  // Serve all files in the web/static relative directory under /.
  // StaticRoute.directory manages the tail-match internally, so we no
  // longer pass a '/**' path here (see serverpod PR #4443).
  final root = Directory(Uri(path: 'web/static').toFilePath());
  pod.webServer.addRoute(StaticRoute.directory(root), '/');

  // Start the server.
  await pod.start();
}
