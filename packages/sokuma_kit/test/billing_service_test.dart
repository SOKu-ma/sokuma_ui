import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sokuma_kit/billing.dart';

class _Gateway implements BillingGateway {
  Set<String> active = {};
  Set<String> afterPurchase = {};
  Set<String> afterRestore = {};
  BillingErrorCode? startError, readError, purchaseError, restoreError;
  Completer<void>? readGate, purchaseGate;
  int starts = 0;
  bool disposed = false;
  late EntitlementsListener emit;

  void _throwIf(BillingErrorCode? code) {
    if (code != null) throw BillingException(code);
  }

  @override
  Future<void> start(
    BillingConfig config,
    EntitlementsListener onChanged,
  ) async {
    starts++;
    _throwIf(startError);
    emit = onChanged;
  }

  @override
  Future<Set<String>> activeEntitlementIds() async {
    final result = active;
    await readGate?.future;
    _throwIf(readError);
    return result;
  }

  @override
  Future<List<BillingOffer>> offers(BillingConfig config) async => [
    for (final plan in config.plans)
      BillingOffer(plan: plan, priceText: 'test'),
  ];

  @override
  Future<Set<String>> purchase(BillingConfig config, BillingPlan plan) async {
    await purchaseGate?.future;
    _throwIf(purchaseError);
    return active = afterPurchase;
  }

  @override
  Future<Set<String>> restore() async {
    _throwIf(restoreError);
    return active = afterRestore;
  }

  @override
  void dispose() => disposed = true;
}

BillingConfig _config({String? apiKey = 'test_key'}) => BillingConfig(
  apiKey: apiKey,
  plans: [
    BillingPlan(
      id: 'once',
      packageId: 'test_once',
      kind: BillingPlanKind.lifetime,
      entitlementIds: ['pro'],
    ),
    BillingPlan(
      id: 'bundle',
      packageId: 'test_bundle',
      kind: BillingPlanKind.subscription,
      entitlementIds: ['pro', 'extra'],
    ),
  ],
);

void main() {
  late _Gateway gateway;
  late BillingService service;

  setUp(() {
    gateway = _Gateway();
    service = BillingService(_config(), gateway: gateway);
  });

  Future<BillingOutcome> purchase([String id = 'once']) async =>
      (await service.purchase(id)).outcome;

  group('設定', () {
    test('プランの id の重なりと、権利のないプランは作れない', () {
      BillingPlan plan(List<String> ids) => BillingPlan(
        id: 'a',
        packageId: 'p',
        kind: BillingPlanKind.lifetime,
        entitlementIds: ids,
      );
      expect(() => plan([]), throwsArgumentError);
      expect(
        () => BillingConfig(
          apiKey: 'test_key',
          plans: [
            plan(['pro']),
            plan(['pro']),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('キーがなければ SDK に触れず unavailable', () async {
      for (final key in [null, '']) {
        service = BillingService(_config(apiKey: key), gateway: gateway);
        expect(service.isAvailable, isFalse);
        expect(await purchase(), BillingOutcome.unavailable);
        expect((await service.restore()).outcome, BillingOutcome.unavailable);
        await expectLater(service.start(), throwsA(isA<BillingException>()));
      }
      expect(gateway.starts, 0);
    });
  });

  group('状態', () {
    test('読むまでは unknown、読めたら流れる', () async {
      gateway.active = {'pro'};
      expect(service.state, const BillingState.unknown());
      final next = service.states.first;
      await service.start();
      expect(service.state.isActive('pro'), isTrue);
      expect(await next, service.state);
    });

    test('同じ状態は続けて流さない', () async {
      final seen = <BillingState>[];
      service.states.listen(seen.add);
      await service.start();
      gateway.emit({'pro'});
      gateway.emit({'pro'});
      gateway.emit({});
      await pumpEventQueue();
      expect(seen, [
        BillingState.known(const []),
        BillingState.known(const ['pro']),
        BillingState.known(const []),
      ]);
    });

    test('読めなかったときは、分かっている状態を変えない', () async {
      gateway.active = {'pro'};
      await service.start();
      gateway.readError = BillingErrorCode.network;
      await expectLater(service.refresh(), throwsA(isA<BillingException>()));
      expect(service.state.isActive('pro'), isTrue);
    });

    test('読んでいる間に届いた新しい状態を、古い結果で上書きしない', () async {
      await service.start();
      gateway.readGate = Completer();
      final reading = service.refresh();
      await pumpEventQueue();
      gateway.emit({'pro'});
      gateway.readGate!.complete();
      expect((await reading).isActive('pro'), isTrue);
    });

    test('準備に失敗しても、次の呼び出しでやり直す', () async {
      gateway.startError = BillingErrorCode.network;
      await expectLater(service.start(), throwsA(isA<BillingException>()));
      gateway.startError = null;
      await service.start();
      await service.refresh();
      expect(gateway.starts, 2);
      expect(service.state.isKnown, isTrue);
    });

    test('dispose のあとに変化が届いても落ちない', () async {
      await service.start();
      await service.dispose();
      expect(gateway.disposed, isTrue);
      gateway.emit({'pro'});
    });
  });

  group('購入', () {
    test('権利が有効になれば purchased', () async {
      gateway.afterPurchase = {'pro'};
      final result = await service.purchase('once');
      expect(result.outcome, BillingOutcome.purchased);
      expect(result.unlocked, isTrue);
      expect(result.state.isActive('pro'), isTrue);
    });

    test('権利が有効にならなければ notActive', () async {
      expect(await purchase(), BillingOutcome.notActive);
    });

    test('複数の権利のプランは、すべて有効で purchased', () async {
      gateway.afterPurchase = {'pro'};
      expect(await purchase('bundle'), BillingOutcome.notActive);
      gateway.afterPurchase = {'pro', 'extra'};
      expect(await purchase('bundle'), BillingOutcome.purchased);
    });

    test('設定にないプランは planNotFound', () async {
      expect(await purchase('none'), BillingOutcome.planNotFound);
    });

    test('SDK の失敗は結果の型になる', () async {
      const cases = {
        BillingErrorCode.cancelled: BillingOutcome.cancelled,
        BillingErrorCode.pending: BillingOutcome.pending,
        BillingErrorCode.planNotFound: BillingOutcome.planNotFound,
        BillingErrorCode.network: BillingOutcome.network,
        BillingErrorCode.unavailable: BillingOutcome.unavailable,
        BillingErrorCode.unknown: BillingOutcome.failed,
      };
      for (final MapEntry(key: code, value: outcome) in cases.entries) {
        gateway.purchaseError = code;
        final result = await service.purchase('once');
        expect(result.outcome, outcome);
        expect(result.unlocked, isFalse);
      }
    });

    test('購入済みなら読み直して戻す', () async {
      gateway
        ..purchaseError = BillingErrorCode.alreadyOwned
        ..afterRestore = {'pro'};
      expect(await purchase(), BillingOutcome.restored);
    });

    test('購入済みなのに戻せなければ ownedButNotRestored', () async {
      gateway.purchaseError = BillingErrorCode.alreadyOwned;
      expect(await purchase(), BillingOutcome.ownedButNotRestored);
      gateway.restoreError = BillingErrorCode.unknown;
      expect(await purchase(), BillingOutcome.ownedButNotRestored);
    });

    test('購入の途中は、次の購入も復元も busy', () async {
      gateway
        ..purchaseGate = Completer()
        ..afterPurchase = {'pro'};
      final first = purchase();
      expect(await purchase(), BillingOutcome.busy);
      expect((await service.restore()).outcome, BillingOutcome.busy);
      gateway.purchaseGate!.complete();
      expect(await first, BillingOutcome.purchased);
    });
  });

  group('復元', () {
    test('設定した権利があれば restored、なければ nothingToRestore', () async {
      gateway.afterRestore = {'unrelated'};
      expect(
        (await service.restore()).outcome,
        BillingOutcome.nothingToRestore,
      );
      gateway.afterRestore = {'extra'};
      expect((await service.restore()).outcome, BillingOutcome.restored);
    });

    test('失敗は結果の型になる', () async {
      gateway.restoreError = BillingErrorCode.network;
      expect((await service.restore()).outcome, BillingOutcome.network);
    });
  });
}
