import 'package:flutter_test/flutter_test.dart';
import 'package:stripepod_flutter/src/logic/auth_redirect.dart';

void main() {
  test('sends a signed-out user to sign in from any page', () {
    expect(authRedirect(signedIn: false, location: '/'), signInPath);
    expect(
      authRedirect(signedIn: false, location: '/check-payment'),
      signInPath,
    );
  });

  test('keeps a signed-out user on the sign-in page', () {
    expect(authRedirect(signedIn: false, location: signInPath), isNull);
  });

  test('sends a signed-in user away from the sign-in page', () {
    expect(authRedirect(signedIn: true, location: signInPath), '/');
  });

  test('lets a signed-in user open app pages', () {
    expect(authRedirect(signedIn: true, location: '/'), isNull);
    expect(authRedirect(signedIn: true, location: '/check-payment'), isNull);
  });
}
