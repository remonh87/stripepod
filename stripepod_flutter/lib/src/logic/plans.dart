import 'package:stripepod_client/stripepod_client.dart';

bool isSubscribed(Subscription? subscription) =>
    subscription?.status == 'active' || subscription?.status == 'past_due';

// The most expensive plan is the highest tier.
List<SubscriptionPlan> sortedByTier(List<SubscriptionPlan> plans) =>
    [...plans]..sort((a, b) => a.unitAmount.compareTo(b.unitAmount));

// Null for rows stored before the price was, and for a price no longer listed.
SubscriptionPlan? currentPlan(
  List<SubscriptionPlan> plans,
  Subscription? subscription,
) => plans
    .where((plan) => plan.priceId == subscription?.stripePriceId)
    .firstOrNull;

List<SubscriptionPlan> upgradesFor(
  SubscriptionPlan plan,
  List<SubscriptionPlan> plans,
) => [
  for (final other in sortedByTier(plans))
    if (other.unitAmount > plan.unitAmount &&
        other.interval == plan.interval &&
        other.intervalCount == plan.intervalCount &&
        other.currency == plan.currency)
      other,
];
