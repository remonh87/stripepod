const signInPath = '/sign-in';

String? authRedirect({required bool signedIn, required String location}) {
  final onSignIn = location == signInPath;
  if (!signedIn && !onSignIn) return signInPath;
  if (signedIn && onSignIn) return '/';
  return null;
}
