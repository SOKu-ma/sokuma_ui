/// 売り方の種類。
enum BillingPlanKind {
  /// 買い切り。
  lifetime,

  /// サブスクリプション。
  subscription,
}

/// アプリで売る 1 つのプラン。ID はすべてアプリ側から渡す。
class BillingPlan {
  /// [entitlementIds] は、買うと有効になる権利。複数の権利をまとめて付ける
  /// プランでは 2 つ以上を渡す。
  BillingPlan({
    required this.id,
    required this.packageId,
    required this.kind,
    required Iterable<String> entitlementIds,
  }) : entitlementIds = Set.unmodifiable(entitlementIds) {
    if (this.entitlementIds.isEmpty) {
      throw ArgumentError.value(entitlementIds, 'entitlementIds', '1 つ以上要る');
    }
  }

  /// アプリの中でプランを見分ける名前。ストアの商品 ID ではない。
  final String id;

  /// RevenueCat のパッケージの識別子。
  final String packageId;

  final BillingPlanKind kind;
  final Set<String> entitlementIds;
}

/// 課金の設定。
class BillingConfig {
  BillingConfig({
    required this.apiKey,
    required Iterable<BillingPlan> plans,
    this.offeringId,
    this.debugLogs = false,
  }) : plans = List.unmodifiable(plans) {
    final ids = this.plans.map((plan) => plan.id).toSet();
    if (ids.length != this.plans.length) {
      throw ArgumentError.value(plans, 'plans', 'id が重なっている');
    }
  }

  /// RevenueCat の公開 SDK キー。null か空なら課金は使えない状態になる
  /// （鍵を渡さないビルドでもアプリが動くようにするため）。
  final String? apiKey;

  /// 売るプラン。並びはそのまま [BillingPlan] の表示順になる。
  final List<BillingPlan> plans;

  /// 使うオファリング。null なら RevenueCat 側で「現在」にしている物を使う。
  final String? offeringId;

  /// SDK の詳しいログを出すか。
  final bool debugLogs;

  bool get isAvailable => apiKey?.isNotEmpty ?? false;

  BillingPlan? planById(String id) {
    for (final plan in plans) {
      if (plan.id == id) return plan;
    }
    return null;
  }
}
