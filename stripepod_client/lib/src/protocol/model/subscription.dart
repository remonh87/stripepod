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

abstract class Subscription
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Subscription._({
    this.id,
    required this.userId,
    required this.stripeCustomerId,
    required this.stripeSubscriptionId,
    required this.status,
    this.stripePriceId,
    bool? cancelAtPeriodEnd,
    this.currentPeriodEnd,
    required this.createdAt,
  }) : cancelAtPeriodEnd = cancelAtPeriodEnd ?? false;

  factory Subscription({
    int? id,
    required _isc.UuidValue userId,
    required String stripeCustomerId,
    required String stripeSubscriptionId,
    required String status,
    String? stripePriceId,
    bool? cancelAtPeriodEnd,
    DateTime? currentPeriodEnd,
    required DateTime createdAt,
  }) = _SubscriptionImpl;

  factory Subscription.fromJson(Map<String, dynamic> jsonSerialization) {
    return Subscription(
      id: jsonSerialization['id'] as int?,
      userId: _isc.UuidValueJsonExtension.fromJson(jsonSerialization['userId']),
      stripeCustomerId: jsonSerialization['stripeCustomerId'] as String,
      stripeSubscriptionId: jsonSerialization['stripeSubscriptionId'] as String,
      status: jsonSerialization['status'] as String,
      stripePriceId: jsonSerialization['stripePriceId'] as String?,
      cancelAtPeriodEnd: jsonSerialization['cancelAtPeriodEnd'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(
              jsonSerialization['cancelAtPeriodEnd'],
            ),
      currentPeriodEnd: jsonSerialization['currentPeriodEnd'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['currentPeriodEnd'],
            ),
      createdAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  _isc.UuidValue userId;

  String stripeCustomerId;

  String stripeSubscriptionId;

  String status;

  String? stripePriceId;

  bool cancelAtPeriodEnd;

  DateTime? currentPeriodEnd;

  DateTime createdAt;

  /// Returns a shallow copy of this [Subscription]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Subscription copyWith({
    int? id,
    _isc.UuidValue? userId,
    String? stripeCustomerId,
    String? stripeSubscriptionId,
    String? status,
    String? stripePriceId,
    bool? cancelAtPeriodEnd,
    DateTime? currentPeriodEnd = const _isc.$UndefinedDateTime(),
    DateTime? createdAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Subscription',
      if (id != null) 'id': id,
      'userId': userId.toJson(),
      'stripeCustomerId': stripeCustomerId,
      'stripeSubscriptionId': stripeSubscriptionId,
      'status': status,
      if (stripePriceId != null) 'stripePriceId': stripePriceId,
      'cancelAtPeriodEnd': cancelAtPeriodEnd,
      if (currentPeriodEnd != null)
        'currentPeriodEnd': currentPeriodEnd?.toJson(),
      'createdAt': createdAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Subscription',
      if (id != null) 'id': id,
      'userId': userId.toJson(),
      'stripeCustomerId': stripeCustomerId,
      'stripeSubscriptionId': stripeSubscriptionId,
      'status': status,
      if (stripePriceId != null) 'stripePriceId': stripePriceId,
      'cancelAtPeriodEnd': cancelAtPeriodEnd,
      if (currentPeriodEnd != null)
        'currentPeriodEnd': currentPeriodEnd?.toJson(),
      'createdAt': createdAt.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _SubscriptionImpl extends Subscription {
  _SubscriptionImpl({
    int? id,
    required _isc.UuidValue userId,
    required String stripeCustomerId,
    required String stripeSubscriptionId,
    required String status,
    String? stripePriceId,
    bool? cancelAtPeriodEnd,
    DateTime? currentPeriodEnd,
    required DateTime createdAt,
  }) : super._(
         id: id,
         userId: userId,
         stripeCustomerId: stripeCustomerId,
         stripeSubscriptionId: stripeSubscriptionId,
         status: status,
         stripePriceId: stripePriceId,
         cancelAtPeriodEnd: cancelAtPeriodEnd,
         currentPeriodEnd: currentPeriodEnd,
         createdAt: createdAt,
       );

  /// Returns a shallow copy of this [Subscription]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Subscription copyWith({
    Object? id = _Undefined,
    _isc.UuidValue? userId,
    String? stripeCustomerId,
    String? stripeSubscriptionId,
    String? status,
    Object? stripePriceId = _Undefined,
    bool? cancelAtPeriodEnd,
    DateTime? currentPeriodEnd = const _isc.$UndefinedDateTime(),
    DateTime? createdAt,
  }) {
    return Subscription(
      id: id is int? ? id : this.id,
      userId: userId ?? this.userId,
      stripeCustomerId: stripeCustomerId ?? this.stripeCustomerId,
      stripeSubscriptionId: stripeSubscriptionId ?? this.stripeSubscriptionId,
      status: status ?? this.status,
      stripePriceId: stripePriceId is String?
          ? stripePriceId
          : this.stripePriceId,
      cancelAtPeriodEnd: cancelAtPeriodEnd ?? this.cancelAtPeriodEnd,
      currentPeriodEnd: currentPeriodEnd is _isc.UndefinedSentinel
          ? this.currentPeriodEnd
          : currentPeriodEnd,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
