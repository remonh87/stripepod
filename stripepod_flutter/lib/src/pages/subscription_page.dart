import 'package:flutter/material.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/logic/plans.dart';
import 'package:stripepod_flutter/src/logic/subscription_controller.dart';
import 'package:stripepod_flutter/src/widgets/app_colors.dart';
import 'package:stripepod_flutter/src/widgets/subscription/cancel_confirmation.dart';
import 'package:stripepod_flutter/src/widgets/subscription/charge_note.dart';
import 'package:stripepod_flutter/src/widgets/subscription/plan_picker.dart';
import 'package:stripepod_flutter/src/widgets/subscription/subscription_overview.dart';

import '../widgets/web/subscription_payment_web.dart'
    if (dart.library.io) '../widgets/web/subscription_payment_stub.dart';

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({
    required this.client,
    this.redirectStatus,
    this.upgradeTo,
    super.key,
  });

  final Client client;

  /// Set by Stripe when the web payment redirects back to this screen.
  final String? redirectStatus;

  /// The price of the upgrade the web payment was for, if it was one.
  final String? upgradeTo;

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  late final _controller = SubscriptionController(widget.client);

  @override
  void initState() {
    super.initState();
    _controller.load(
      redirectStatus: widget.redirectStatus,
      upgradeTo: widget.upgradeTo,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _cancel(SubscriptionPlan? plan) async {
    final confirmed = await showCancelConfirmation(
      context,
      plan: plan,
      periodEnd: _controller.subscription?.currentPeriodEnd?.toLocal(),
    );
    if (confirmed == true) await _controller.cancel();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final subscription = _controller.subscription;
        final status = subscription?.status;
        final clientSecret = _controller.clientSecret;
        final subscribed = status == 'active' || status == 'past_due';
        final plans = sortedByTier(_controller.plans);
        final plan = currentPlan(_controller.plans, subscription);

        final Widget content;
        if (_controller.loading) {
          content = const Center(child: CircularProgressIndicator());
        } else if (clientSecret != null) {
          content = SubscriptionPayment(
            clientSecret: clientSecret,
            returnPath: _controller.returnPath,
            onError: _controller.paymentFailed,
          );
        } else if (subscribed && _controller.choosingUpgrade) {
          content = PlanPicker(
            plans: plans,
            offered: upgradesFor(plan!, _controller.plans),
            selectedPriceId: _controller.selectedPriceId,
            title: 'Upgrade your plan',
            subtitle: 'Your new plan starts right away.',
            action: 'Upgrade to',
            onSelect: _controller.selectPlan,
            onConfirm: _controller.upgrade,
            footnote: ChargeNote(last4: _controller.cardLast4),
          );
        } else if (subscribed) {
          content = ListView(
            children: [
              SubscriptionOverview(
                subscription: subscription!,
                plans: plans,
                plan: plan,
                upgrade: plan == null
                    ? null
                    : upgradesFor(plan, _controller.plans).firstOrNull,
                onUpgrade: _controller.openUpgradePicker,
                onCancel: () => _cancel(plan),
              ),
            ],
          );
        } else {
          content = PlanPicker(
            plans: plans,
            offered: plans,
            selectedPriceId: _controller.selectedPriceId,
            title: 'Choose a plan',
            subtitle: 'Billed through Stripe. Cancel any time.',
            action: 'Subscribe to',
            onSelect: _controller.selectPlan,
            onConfirm: _controller.subscribe,
          );
        }

        final scaffold = Scaffold(
          backgroundColor: groundColor,
          appBar: AppBar(
            backgroundColor: groundColor,
            foregroundColor: inkColor,
            centerTitle: true,
            title: const Text(
              'Subscription',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: content),
                      if (_controller.message.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          _controller.message,
                          style: const TextStyle(color: _dangerColor),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        return PopScope(
          canPop: !_controller.choosingUpgrade,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _controller.closeUpgradePicker();
          },
          child: scaffold,
        );
      },
    );
  }
}

const _dangerColor = Color(0xFFB42318);
