import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/retry.dart';
import 'package:stripepod_flutter/src/wallet_config.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({
    required this.client,
    super.key,
  });

  final Client client;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  Subscription? _subscription;
  String _message = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _subscription = await widget.client.subscription.getSubscription();
    } catch (e) {
      _message = 'Failed to load the subscription: $e';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _subscribe() async {
    setState(() {
      _loading = true;
      _message = '';
    });

    try {
      final clientSecret = await widget.client.subscription.subscribe();
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: clientSecret,
          merchantDisplayName: merchantDisplayName,
        ),
      );
      await Stripe.instance.presentPaymentSheet();

      // The webhook activates the subscription, usually within seconds.
      _subscription = await simpleRetry(
        action: widget.client.subscription.getSubscription,
        retryWhen: (subscription) => subscription?.status == 'incomplete',
      );
    } catch (e) {
      _message = 'Failed to subscribe: $e';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final status = _subscription?.status;
    final periodEnd = _subscription?.currentPeriodEnd?.toLocal();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.indigo,
        title: const Text(
          'Subscription',
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('StripePod monthly: \$10 per month'),
              const SizedBox(height: 16),
              if (status != null) Text('Status: $status'),
              if (status == 'active' && periodEnd != null)
                Text(
                  'Renews on ${periodEnd.toIso8601String().substring(0, 10)}',
                ),
              const SizedBox(height: 32),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (status != 'active' && status != 'past_due')
                ElevatedButton(
                  onPressed: _subscribe,
                  child: const Text('Subscribe'),
                ),
              const SizedBox(height: 16),
              Text(_message),
            ],
          ),
        ),
      ),
    );
  }
}
