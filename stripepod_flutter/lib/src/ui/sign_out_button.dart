import 'package:flutter/material.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart';
import 'package:stripepod_client/stripepod_client.dart';

class SignOutButton extends StatelessWidget {
  const SignOutButton({
    required this.client,
    super.key,
  });

  final Client client;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Sign out',
      icon: const Icon(Icons.logout, color: Colors.white),
      onPressed: () => client.auth.signOutDevice(),
    );
  }
}
