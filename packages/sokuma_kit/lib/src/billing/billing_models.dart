import 'package:flutter/foundation.dart' show setEquals;

import 'billing_config.dart';

/// 今有効な権利。
class BillingState {
  /// まだ一度も読めていない。無料と決めつけず、保存しておいた前回の状態などを使う。
  const BillingState.unknown()
    : isKnown = false,
      activeEntitlementIds = const {};

  BillingState.known(Iterable<String> activeEntitlementIds)
    : isKnown = true,
      activeEntitlementIds = Set.unmodifiable(activeEntitlementIds);

  final bool isKnown;
  final Set<String> activeEntitlementIds;

  bool isActive(String entitlementId) =>
      activeEntitlementIds.contains(entitlementId);

  /// [plan] を買うと付く権利が、すべて有効か。
  bool covers(BillingPlan plan) =>
      activeEntitlementIds.containsAll(plan.entitlementIds);

  @override
  bool operator ==(Object other) =>
      other is BillingState &&
      other.isKnown == isKnown &&
      setEquals(other.activeEntitlementIds, activeEntitlementIds);

  @override
  int get hashCode =>
      Object.hash(isKnown, Object.hashAllUnordered(activeEntitlementIds));

  @override
  String toString() =>
      isKnown ? 'BillingState($activeEntitlementIds)' : 'BillingState.unknown';
}

enum BillingPeriodUnit { day, week, month, year }

/// 「7 日」「1 か月」のような期間。
class BillingPeriod {
  const BillingPeriod(this.count, this.unit);

  final int count;
  final BillingPeriodUnit unit;

  @override
  bool operator ==(Object other) =>
      other is BillingPeriod && other.count == count && other.unit == unit;

  @override
  int get hashCode => Object.hash(count, unit);

  @override
  String toString() => 'BillingPeriod($count ${unit.name})';
}

/// ストアから読んだ、今買えるプラン。
class BillingOffer {
  const BillingOffer({
    required this.plan,
    required this.priceText,
    this.pricePerMonthText,
    this.freeTrial,
  });

  final BillingPlan plan;

  /// 通貨記号つきの価格。ストアの表記のまま表示する。
  final String priceText;

  /// 1 か月あたりの価格。サブスクリプションで分かるときだけ。
  final String? pricePerMonthText;

  /// この利用者が使える無料体験。使えない・分からないときは null。
  final BillingPeriod? freeTrial;
}

/// 購入・復元の結果。
enum BillingOutcome {
  /// 買えて、権利が有効になった。
  purchased,

  /// 前に買った物を読み直して、権利が有効になった。
  restored,

  /// 利用者が取り消した。
  cancelled,

  /// 承認待ち（保護者の承認など）。承認されると状態の変化として届く。
  pending,

  /// ストアの処理は終わったが、権利が有効になっていない。
  notActive,

  /// 購入済みとされたが、権利を戻せなかった。
  ownedButNotRestored,

  /// 復元したが、有効な権利がなかった。
  nothingToRestore,

  /// プランが設定かストアに見つからない。
  planNotFound,

  /// ほかの購入・復元の途中だった。
  busy,

  /// 通信できなかった。
  network,

  /// このビルド・端末では課金を使えない。
  unavailable,

  /// そのほかの失敗。
  failed,
}

/// 購入・復元の結果と、そのあとの状態。
class BillingResult {
  const BillingResult(this.outcome, this.state, {this.message});

  final BillingOutcome outcome;
  final BillingState state;

  /// 失敗の説明。ログ用で、利用者に見せる文言ではない。
  final String? message;

  /// 権利が有効になったか。
  bool get unlocked =>
      outcome == BillingOutcome.purchased || outcome == BillingOutcome.restored;

  @override
  String toString() => 'BillingResult(${outcome.name}, $state, $message)';
}
