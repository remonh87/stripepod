import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/ui/app_colors.dart';
import 'package:stripepod_flutter/src/ui/sign_out_button.dart';
import 'package:stripepod_flutter/src/wallet_config.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({required this.client, super.key});

  final Client client;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  late Future<Subscription?> _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = widget.client.subscription.getSubscription();
  }

  Future<void> _openSubscription() async {
    await context.push('/subscription');
    // The user may have subscribed on that screen.
    setState(() {
      _subscription = widget.client.subscription.getSubscription();
    });
  }

  @override
  Widget build(BuildContext context) {
    final paymentCard = _MenuCard(
      onTap: () => context.push('/pay'),
      accent: true,
      icon: Icons.credit_card,
      badge: const _Badge(
        label: '\$100.00',
        background: Color(0x29FFFFFF),
        foreground: Colors.white,
      ),
      title: 'One-time payment',
      body: const Text(
        'Pay once with card, Apple Pay or Google Pay.',
        style: TextStyle(fontSize: 15, height: 1.45, color: Color(0xFFE4E2FF)),
      ),
      action: 'Go to checkout',
    );

    final subscriptionCard = FutureBuilder(
      future: _subscription,
      builder: (context, snapshot) {
        final status = snapshot.data?.status;
        final subscribed = status == 'active' || status == 'past_due';
        final periodEnd = snapshot.data?.currentPeriodEnd?.toLocal();
        final String description;
        if (snapshot.hasError) {
          description = 'Could not load your subscription.';
        } else if (status == 'active' && periodEnd != null) {
          description =
              'Renews on ${periodEnd.toIso8601String().substring(0, 10)}.';
        } else if (status == 'past_due') {
          description = 'Your last payment did not go through.';
        } else {
          description = 'Pick a monthly plan. Upgrade or cancel any time.';
        }
        return _MenuCard(
          onTap: _openSubscription,
          accent: false,
          icon: Icons.autorenew,
          badge: subscribed
              ? _Badge(
                  label: status == 'active' ? 'Active' : 'Payment due',
                  background: const Color(0xFFE2F5EA),
                  foreground: const Color(0xFF0F6B42),
                )
              : null,
          title: 'Subscription',
          body: Text(
            description,
            style: const TextStyle(
              fontSize: 15,
              height: 1.45,
              color: mutedColor,
            ),
          ),
          action: subscribed ? 'Manage subscription' : 'See plans',
        );
      },
    );

    return Scaffold(
      backgroundColor: groundColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: inkColor,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.lock_outline,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'StripePod',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: inkColor,
                      ),
                    ),
                    const Spacer(),
                    if (!livemode)
                      const _Badge(
                        label: 'Test mode',
                        background: Color(0xFFFFF1DC),
                        foreground: Color(0xFF8A4B00),
                      ),
                    SignOutButton(client: widget.client, color: inkColor),
                  ],
                ),
                const SizedBox(height: 32),
                const Text(
                  'Welcome back',
                  style: TextStyle(fontSize: 15, color: mutedColor),
                ),
                const SizedBox(height: 6),
                const Text(
                  'What would you like to do?',
                  style: TextStyle(
                    fontSize: 32,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    color: inkColor,
                  ),
                ),
                const SizedBox(height: 28),
                LayoutBuilder(
                  builder: (context, constraints) => constraints.maxWidth >= 720
                      ? IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: paymentCard),
                              const SizedBox(width: 24),
                              Expanded(child: subscriptionCard),
                            ],
                          ),
                        )
                      : Column(
                          children: [
                            paymentCard,
                            const SizedBox(height: 16),
                            subscriptionCard,
                          ],
                        ),
                ),
                const SizedBox(height: 32),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline, size: 15, color: mutedColor),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Card details go straight to Stripe, never to our server.',
                        style: TextStyle(fontSize: 13, color: mutedColor),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.onTap,
    required this.accent,
    required this.icon,
    required this.badge,
    required this.title,
    required this.body,
    required this.action,
  });

  final VoidCallback onTap;

  /// The filled indigo card; the other one is white.
  final bool accent;
  final IconData icon;
  final Widget? badge;
  final String title;
  final Widget body;
  final String action;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: accent ? accentColor : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: accent ? BorderSide.none : const BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: accent
                          ? const Color(0x29FFFFFF)
                          : const Color(0xFFEEEDFD),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      icon,
                      color: accent ? Colors.white : accentColor,
                    ),
                  ),
                  const Spacer(),
                  ?badge,
                ],
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: accent ? Colors.white : inkColor,
                ),
              ),
              const SizedBox(height: 6),
              body,
              const SizedBox(height: 18),
              Row(
                children: [
                  Text(
                    action,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: accent ? Colors.white : accentColor,
                    ),
                  ),
                  const Spacer(),
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: accent ? Colors.white : inkColor,
                    child: Icon(
                      Icons.arrow_forward,
                      size: 18,
                      color: accent ? accentColor : Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}
