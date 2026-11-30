import 'package:flutter_test/flutter_test.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart';
import 'package:stripepod_client/stripepod_client.dart';

void main() {
  test('the client exposes email + password sign-in and nothing else', () {
    final client = Client('http://localhost:8080/')
      ..authSessionManager = FlutterAuthSessionManager();

    final idp = client.auth.idp;

    expect(idp.hasEmail, isTrue);
    expect(idp.hasEmailOtp, isFalse);
    expect(idp.count, 1);
  });
}
