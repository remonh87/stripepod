import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/retry.dart';
import 'package:stripepod_flutter/src/wallet_config.dart';

import 'platforms/subscription_payment_web.dart'
    if (dart.library.io) 'platforms/subscription_payment_stub.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({
    required this.client,
    this.redirectStatus,
    super.key,
  });

  final Client client;

  /// Set by Stripe when the web payment redirects back to this screen.
  final String? redirectStatus;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  Subscription? _subscription;
  List<SubscriptionPlan> _plans = [];
  String _message = '';
  bool _loading = true;
  String? _clientSecret;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      if (widget.redirectStatus == 'succeeded') {
        await _awaitActivation();
      } else {
        _subscription = await widget.client.subscription.getSubscription();
        _plans = await widget.client.subscription.listPlans();
        if (widget.redirectStatus == 'failed') _message = 'Payment failed';
      }
    } catch (e) {
      _message = 'Failed to load the subscription: $e';
    }
    if (mounted) setState(() => _loading = false);
  }

  // The webhook activates the subscription, usually within seconds.
  Future<void> _awaitActivation() async {
    _subscription = await simpleRetry(
      action: widget.client.subscription.getSubscription,
      retryWhen: (subscription) => subscription?.status == 'incomplete',
    );
  }

  Future<void> _subscribe(String priceId) async {
    setState(() {
      _loading = true;
      _message = '';
    });

    try {
      final clientSecret = await widget.client.subscription.subscribe(
        priceId,
      );
      if (kIsWeb) {
        if (mounted) {
          setState(() {
            _clientSecret = clientSecret;
            _loading = false;
          });
        }
        return;
      }
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: clientSecret,
          merchantDisplayName: merchantDisplayName,
        ),
      );
      await Stripe.instance.presentPaymentSheet();
      await _awaitActivation();
    } on StripeException catch (e) {
      // Closing the payment sheet is not a failure.
      if (e.error.code != FailureCode.Canceled) {
        _message = 'Failed to subscribe: $e';
      }
    } catch (e) {
      _message = 'Failed to subscribe: $e';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final status = _subscription?.status;
    final periodEnd = _subscription?.currentPeriodEnd?.toLocal();
    final clientSecret = _clientSecret;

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
              if (status != null) Text('Status: $status'),
              if (status == 'active' && periodEnd != null)
                Text(
                  'Current period ends on ${periodEnd.toIso8601String().substring(0, 10)}',
                ),
              const SizedBox(height: 32),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (clientSecret != null)
                Expanded(
                  child: SubscriptionPayment(
                    clientSecret: clientSecret,
                    onError: (error) =>
                        setState(() => _message = 'Failed to pay: $error'),
                  ),
                )
              else if (status != 'active' && status != 'past_due') ...[
                if (_plans.isEmpty) const Text('No plans found in Stripe'),
                for (final plan in _plans)
                  ListTile(
                    title: Text(plan.name),
                    subtitle: Text(_formatPrice(plan)),
                    trailing: ElevatedButton(
                      onPressed: () => _subscribe(plan.priceId),
                      child: const Text('Select'),
                    ),
                  ),
              ],
              const SizedBox(height: 16),
              Text(_message),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatPrice(SubscriptionPlan plan) {
  final amount =
      '${(plan.unitAmount / 100).toStringAsFixed(2)} ${plan.currency.toUpperCase()}';
  return plan.intervalCount == 1
      ? '$amount per ${plan.interval}'
      : '$amount every ${plan.intervalCount} ${plan.interval}s';
}
