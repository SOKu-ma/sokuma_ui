import 'billing_config.dart';
import 'billing_models.dart';

/// 課金 SDK の失敗の種類。
enum BillingErrorCode {
  cancelled,
  pending,
  alreadyOwned,
  planNotFound,
  network,
  unavailable,
  unknown,
}

class BillingException implements Exception {
  const BillingException(this.code, [this.message]);

  final BillingErrorCode code;
  final String? message;

  @override
  String toString() => 'BillingException(${code.name}, $message)';
}

/// 有効な権利の変化を受け取る。
typedef EntitlementsListener = void Function(Set<String> activeEntitlementIds);

/// 課金 SDK との境目。テストでは偽物に差し替える。
///
/// 失敗は [BillingException] で投げる。返す権利は、今有効な物すべて。
abstract interface class BillingGateway {
  /// SDK を使えるようにし、以後の権利の変化を [onChanged] に渡す。
  Future<void> start(BillingConfig config, EntitlementsListener onChanged);

  Future<Set<String>> activeEntitlementIds();

  /// 買えるプランを [BillingConfig.plans] の順で返す。ストアにない物は含めない。
  Future<List<BillingOffer>> offers(BillingConfig config);

  Future<Set<String>> purchase(BillingConfig config, BillingPlan plan);

  Future<Set<String>> restore();

  /// 変化の受け取りをやめる。
  void dispose();
}
