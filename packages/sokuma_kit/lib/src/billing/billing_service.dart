import 'dart:async';

import 'billing_config.dart';
import 'billing_gateway.dart';
import 'billing_models.dart';
import 'revenuecat_gateway.dart';

/// 課金の入口。状態の流れ・買えるプラン・購入・復元をまとめる。
///
/// 購入と復元は例外を投げず、[BillingResult] で返す。
class BillingService {
  BillingService(this.config, {BillingGateway? gateway})
    : _gateway = gateway ?? RevenueCatGateway();

  final BillingConfig config;
  final BillingGateway _gateway;

  final _states = StreamController<BillingState>.broadcast();
  BillingState _state = const BillingState.unknown();
  int _updates = 0;
  Future<void>? _starting;
  bool _busy = false;

  /// 課金を使えるビルドか（SDK キーが渡されているか）。
  bool get isAvailable => config.isAvailable;

  BillingState get state => _state;

  /// 状態の変化。今の値は流れないので、最初の表示には [state] を使う。
  Stream<BillingState> get states => _states.stream;

  /// 起動時に呼ぶ。SDK を準備して今の状態を読む。
  ///
  /// 失敗したら [BillingException] を投げる。もう一度呼べばやり直す。
  Future<void> start() async {
    await _ensureStarted();
    await refresh();
  }

  /// 今の状態を読み直す。失敗したら [BillingException] を投げ、状態は変えない。
  Future<BillingState> refresh() async {
    await _ensureStarted();
    final before = _updates;
    final active = await _gateway.activeEntitlementIds();
    // 読んでいる間に購入などで新しい状態が届いていたら、古い結果で上書きしない。
    if (before == _updates) _apply(active);
    return _state;
  }

  /// 今買えるプラン。失敗したら [BillingException] を投げる。
  Future<List<BillingOffer>> offers() async {
    await _ensureStarted();
    return _gateway.offers(config);
  }

  /// [planId] は [BillingPlan.id]。
  Future<BillingResult> purchase(String planId) => _exclusive(() async {
    final plan = config.planById(planId);
    if (plan == null) return _result(BillingOutcome.planNotFound);
    await _ensureStarted();
    try {
      _apply(await _gateway.purchase(config, plan));
    } on BillingException catch (error) {
      if (error.code != BillingErrorCode.alreadyOwned) rethrow;
      return _restoreOwned(plan);
    }
    return _result(
      _state.covers(plan) ? BillingOutcome.purchased : BillingOutcome.notActive,
    );
  });

  /// 前に買った物を読み直す。設定したプランの権利が 1 つでも有効なら復元できたとする。
  Future<BillingResult> restore() => _exclusive(() async {
    await _ensureStarted();
    _apply(await _gateway.restore());
    final restored = config.plans.any(
      (plan) => plan.entitlementIds.any(_state.isActive),
    );
    return _result(
      restored ? BillingOutcome.restored : BillingOutcome.nothingToRestore,
    );
  });

  Future<void> dispose() async {
    _gateway.dispose();
    await _states.close();
  }

  /// 入れ直しや機種変更のあとに「購入」を押したとき。
  Future<BillingResult> _restoreOwned(BillingPlan plan) async {
    try {
      _apply(await _gateway.restore());
    } on BillingException catch (error) {
      return _result(BillingOutcome.ownedButNotRestored, error.message);
    }
    return _result(
      _state.covers(plan)
          ? BillingOutcome.restored
          : BillingOutcome.ownedButNotRestored,
    );
  }

  Future<void> _ensureStarted() {
    if (!isAvailable) {
      return Future.error(
        const BillingException(BillingErrorCode.unavailable, 'SDK キーがない'),
      );
    }
    return _starting ??= _start();
  }

  Future<void> _start() async {
    try {
      await _gateway.start(config, _apply);
    } catch (_) {
      _starting = null;
      rethrow;
    }
  }

  Future<BillingResult> _exclusive(
    Future<BillingResult> Function() action,
  ) async {
    if (_busy) return _result(BillingOutcome.busy);
    _busy = true;
    try {
      return await action();
    } on BillingException catch (error) {
      return _result(_outcomeOf(error.code), error.message);
    } catch (error) {
      return _result(BillingOutcome.failed, '$error');
    } finally {
      _busy = false;
    }
  }

  void _apply(Set<String> activeEntitlementIds) {
    _updates++;
    final next = BillingState.known(activeEntitlementIds);
    if (next == _state) return;
    _state = next;
    if (!_states.isClosed) _states.add(next);
  }

  BillingResult _result(BillingOutcome outcome, [String? message]) =>
      BillingResult(outcome, _state, message: message);

  static BillingOutcome _outcomeOf(BillingErrorCode code) => switch (code) {
    BillingErrorCode.cancelled => BillingOutcome.cancelled,
    BillingErrorCode.pending => BillingOutcome.pending,
    BillingErrorCode.alreadyOwned => BillingOutcome.ownedButNotRestored,
    BillingErrorCode.planNotFound => BillingOutcome.planNotFound,
    BillingErrorCode.network => BillingOutcome.network,
    BillingErrorCode.unavailable => BillingOutcome.unavailable,
    BillingErrorCode.unknown => BillingOutcome.failed,
  };
}
