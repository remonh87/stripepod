/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: dead_code, unnecessary_type_check

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_auth_core_client/serverpod_auth_core_client.dart'
    as _iacc;
import 'package:serverpod_auth_idp_client/serverpod_auth_idp_client.dart'
    as _iaic;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'package:stripepod_client/src/protocol/model/subscription_plan.dart'
    as _ivvfdssk;
import 'model/payment.dart' as _ikfleofm;
import 'model/payment_status.dart' as _i00yjj1v;
import 'model/product.dart' as _igfqb4xa;
import 'model/stripe_payment_info.dart' as _i6iefg2g;
import 'model/subscription.dart' as _im2aj3mi;
import 'model/subscription_plan.dart' as _i8juarg7;
export 'model/payment.dart';
export 'model/payment_status.dart';
export 'model/product.dart';
export 'model/stripe_payment_info.dart';
export 'model/subscription.dart';
export 'model/subscription_plan.dart';
export 'client.dart';

class Protocol extends _isc.SerializationManager
    implements _isc.ProtocolDeserializationProvider {
  Protocol._();

  factory Protocol() => _instance;

  static final Protocol _instance = Protocol._().._registerHostProtocols();

  @override
  _isc.ProtocolDeserialization get deserializationMetadata =>
      _isc.ProtocolDeserialization.cached(
        this,
        types: const [
          _isc.getType<_ikfleofm.Payment>,
          _isc.getType<_i00yjj1v.PaymentStatus>,
          _isc.getType<_igfqb4xa.Product>,
          _isc.getType<_i6iefg2g.StripePaymentInfo>,
          _isc.getType<_im2aj3mi.Subscription>,
          _isc.getType<_i8juarg7.SubscriptionPlan>,
          _isc.getType<_ikfleofm.Payment?>,
          _isc.getType<_i00yjj1v.PaymentStatus?>,
          _isc.getType<_igfqb4xa.Product?>,
          _isc.getType<_i6iefg2g.StripePaymentInfo?>,
          _isc.getType<_im2aj3mi.Subscription?>,
          _isc.getType<_i8juarg7.SubscriptionPlan?>,
          _isc.getType<List<_ivvfdssk.SubscriptionPlan>>,
        ],
        modules: const [
          _iaic.Protocol.new,
          _iacc.Protocol.new,
        ],
        classNames: const [
          'Payment',
          'PaymentStatus',
          'Product',
          'StripePaymentInfo',
          'Subscription',
          'SubscriptionPlan',
        ],
      );

  static String? getClassNameFromObjectJson(dynamic data) =>
      _isc.ProtocolDeserialization.readClassName(data);

  @override
  T deserialize<T>(
    dynamic data, [
    Type? t,
  ]) {
    t ??= T;
    final rawDataClassName = _isc.ProtocolDeserialization.readClassName(data);
    final dataClassName = rawDataClassName;
    if (dataClassName != null && dataClassName != getClassNameForType(t)) {
      try {
        return deserializeByClassName({
          'className': dataClassName,
          'data': data,
        });
      } on _isc.DeserializationClassNameNotFoundException catch (_) {
        // If the className is not recognized (e.g., older client receiving
        // data with a new subtype), fall back to deserializing without the
        // className, using the expected type T.
      }
    }

    if (t == _ikfleofm.Payment) {
      return _ikfleofm.Payment.fromJson(data) as T;
    }
    if (t == _i00yjj1v.PaymentStatus) {
      return _i00yjj1v.PaymentStatus.fromJson(data) as T;
    }
    if (t == _igfqb4xa.Product) {
      return _igfqb4xa.Product.fromJson(data) as T;
    }
    if (t == _i6iefg2g.StripePaymentInfo) {
      return _i6iefg2g.StripePaymentInfo.fromJson(data) as T;
    }
    if (t == _im2aj3mi.Subscription) {
      return _im2aj3mi.Subscription.fromJson(data) as T;
    }
    if (t == _i8juarg7.SubscriptionPlan) {
      return _i8juarg7.SubscriptionPlan.fromJson(data) as T;
    }
    if (t == _isc.getType<_ikfleofm.Payment?>()) {
      return (data != null ? _ikfleofm.Payment.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i00yjj1v.PaymentStatus?>()) {
      return (data != null ? _i00yjj1v.PaymentStatus.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_igfqb4xa.Product?>()) {
      return (data != null ? _igfqb4xa.Product.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i6iefg2g.StripePaymentInfo?>()) {
      return (data != null ? _i6iefg2g.StripePaymentInfo.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_im2aj3mi.Subscription?>()) {
      return (data != null ? _im2aj3mi.Subscription.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i8juarg7.SubscriptionPlan?>()) {
      return (data != null ? _i8juarg7.SubscriptionPlan.fromJson(data) : null)
          as T;
    }
    if (t == List<_ivvfdssk.SubscriptionPlan>) {
      return (data as List)
              .map((e) => deserialize<_ivvfdssk.SubscriptionPlan>(e))
              .toList()
          as T;
    }
    final modules = deserializationMetadata.modulesForDeserialization(
      t,
      className: rawDataClassName,
    );
    for (final module in modules) {
      try {
        return module.deserialize<T>(data, t);
      } on _isc.DeserializationTypeNotFoundException catch (_) {}
    }

    return super.deserialize<T>(data, t);
  }

  static String? getClassNameForType(Type type) {
    return switch (type) {
      _ikfleofm.Payment => 'Payment',
      _i00yjj1v.PaymentStatus => 'PaymentStatus',
      _igfqb4xa.Product => 'Product',
      _i6iefg2g.StripePaymentInfo => 'StripePaymentInfo',
      _im2aj3mi.Subscription => 'Subscription',
      _i8juarg7.SubscriptionPlan => 'SubscriptionPlan',
      _ => null,
    };
  }

  @override
  String? getClassNameForObject(Object? data) {
    String? className = super.getClassNameForObject(data);
    if (className != null) return className;

    if (data is Map<String, dynamic> && data['__className__'] is String) {
      return (data['__className__'] as String).replaceFirst('stripepod.', '');
    }

    switch (data) {
      case _ikfleofm.Payment():
        return 'Payment';
      case _i00yjj1v.PaymentStatus():
        return 'PaymentStatus';
      case _igfqb4xa.Product():
        return 'Product';
      case _i6iefg2g.StripePaymentInfo():
        return 'StripePaymentInfo';
      case _im2aj3mi.Subscription():
        return 'Subscription';
      case _i8juarg7.SubscriptionPlan():
        return 'SubscriptionPlan';
    }
    className = _iaic.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.')
          ? className
          : 'serverpod_auth_idp.$className';
    }
    className = _iacc.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.')
          ? className
          : 'serverpod_auth_core.$className';
    }
    return null;
  }

  @override
  dynamic deserializeByClassName(Map<String, dynamic> data) {
    var dataClassName = data['className'];
    if (dataClassName is! String) {
      return super.deserializeByClassName(data);
    }
    if (dataClassName == 'Payment') {
      return deserialize<_ikfleofm.Payment>(data['data']);
    }
    if (dataClassName == 'PaymentStatus') {
      return deserialize<_i00yjj1v.PaymentStatus>(data['data']);
    }
    if (dataClassName == 'Product') {
      return deserialize<_igfqb4xa.Product>(data['data']);
    }
    if (dataClassName == 'StripePaymentInfo') {
      return deserialize<_i6iefg2g.StripePaymentInfo>(data['data']);
    }
    if (dataClassName == 'Subscription') {
      return deserialize<_im2aj3mi.Subscription>(data['data']);
    }
    if (dataClassName == 'SubscriptionPlan') {
      return deserialize<_i8juarg7.SubscriptionPlan>(data['data']);
    }
    if (dataClassName.startsWith('serverpod_auth_idp.')) {
      return _iaic.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(19),
      });
    }
    if (dataClassName.startsWith('serverpod_auth_core.')) {
      return _iacc.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(20),
      });
    }
    return super.deserializeByClassName(data);
  }

  void _registerHostProtocols() {
    _iaic.Protocol().registerHostProtocol('stripepod', this);
    _iacc.Protocol().registerHostProtocol('stripepod', this);
  }

  @override
  String getModuleName() => 'stripepod';

  /// Maps any `Record`s known to this [Protocol] to their JSON representation
  ///
  /// Throws in case the record type is not known.
  ///
  /// This method will return `null` (only) for `null` inputs.
  Map<String, dynamic>? mapRecordToJson(Record? record) {
    if (record == null) {
      return null;
    }
    try {
      return _iaic.Protocol().mapRecordToJson(record);
    } catch (_) {}
    try {
      return _iacc.Protocol().mapRecordToJson(record);
    } catch (_) {}
    throw Exception('Unsupported record type ${record.runtimeType}');
  }
}
