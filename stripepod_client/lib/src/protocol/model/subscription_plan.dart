/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;

abstract class SubscriptionPlan
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SubscriptionPlan._({
    required this.priceId,
    required this.name,
    required this.unitAmount,
    required this.currency,
    required this.interval,
    required this.intervalCount,
  });

  factory SubscriptionPlan({
    required String priceId,
    required String name,
    required int unitAmount,
    required String currency,
    required String interval,
    required int intervalCount,
  }) = _SubscriptionPlanImpl;

  factory SubscriptionPlan.fromJson(Map<String, dynamic> jsonSerialization) {
    return SubscriptionPlan(
      priceId: jsonSerialization['priceId'] as String,
      name: jsonSerialization['name'] as String,
      unitAmount: jsonSerialization['unitAmount'] as int,
      currency: jsonSerialization['currency'] as String,
      interval: jsonSerialization['interval'] as String,
      intervalCount: jsonSerialization['intervalCount'] as int,
    );
  }

  String priceId;

  String name;

  int unitAmount;

  String currency;

  String interval;

  int intervalCount;

  /// Returns a shallow copy of this [SubscriptionPlan]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SubscriptionPlan copyWith({
    String? priceId,
    String? name,
    int? unitAmount,
    String? currency,
    String? interval,
    int? intervalCount,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SubscriptionPlan',
      'priceId': priceId,
      'name': name,
      'unitAmount': unitAmount,
      'currency': currency,
      'interval': interval,
      'intervalCount': intervalCount,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SubscriptionPlan',
      'priceId': priceId,
      'name': name,
      'unitAmount': unitAmount,
      'currency': currency,
      'interval': interval,
      'intervalCount': intervalCount,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _SubscriptionPlanImpl extends SubscriptionPlan {
  _SubscriptionPlanImpl({
    required String priceId,
    required String name,
    required int unitAmount,
    required String currency,
    required String interval,
    required int intervalCount,
  }) : super._(
         priceId: priceId,
         name: name,
         unitAmount: unitAmount,
         currency: currency,
         interval: interval,
         intervalCount: intervalCount,
       );

  /// Returns a shallow copy of this [SubscriptionPlan]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SubscriptionPlan copyWith({
    String? priceId,
    String? name,
    int? unitAmount,
    String? currency,
    String? interval,
    int? intervalCount,
  }) {
    return SubscriptionPlan(
      priceId: priceId ?? this.priceId,
      name: name ?? this.name,
      unitAmount: unitAmount ?? this.unitAmount,
      currency: currency ?? this.currency,
      interval: interval ?? this.interval,
      intervalCount: intervalCount ?? this.intervalCount,
    );
  }
}
