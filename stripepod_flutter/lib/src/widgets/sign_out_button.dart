import 'package:flutter/material.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart';
import 'package:stripepod_client/stripepod_client.dart';

class SignOutButton extends StatelessWidget {
  const SignOutButton({
    required this.client,
    this.color = Colors.white,
    super.key,
  });

  final Client client;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Sign out',
      icon: Icon(Icons.logout, color: color),
      onPressed: () => client.auth.signOutDevice(),
    );
  }
}
