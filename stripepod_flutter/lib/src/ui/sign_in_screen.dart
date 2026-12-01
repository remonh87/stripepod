import 'package:flutter/material.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart';
import 'package:stripepod_client/stripepod_client.dart';

class SignInScreen extends StatelessWidget {
  const SignInScreen({
    required this.client,
    super.key,
  });

  final Client client;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.indigo,
        title: const Text('Sign in', style: TextStyle(color: Colors.white)),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: SignInWidget(
                client: client,
                onError: (error) => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Sign in failed: $error')),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
