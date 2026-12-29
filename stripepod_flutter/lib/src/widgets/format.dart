import 'package:stripepod_client/stripepod_client.dart';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String formatDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

String formatAmount(int unitAmount, String currency) =>
    '${(unitAmount / 100).toStringAsFixed(2)} ${currency.toUpperCase()}';

String formatInterval(SubscriptionPlan plan) => plan.intervalCount == 1
    ? plan.interval
    : '${plan.intervalCount} ${plan.interval}s';

String formatPrice(SubscriptionPlan plan) => plan.intervalCount == 1
    ? '${formatAmount(plan.unitAmount, plan.currency)} per ${plan.interval}'
    : '${formatAmount(plan.unitAmount, plan.currency)} every ${formatInterval(plan)}';
