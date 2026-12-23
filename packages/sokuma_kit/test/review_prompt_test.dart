import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sokuma_kit/review_prompt.dart';

final _now = DateTime.utc(2030, 1, 31);

class _Store implements ReviewPromptStore {
  ReviewPromptRecord record = const ReviewPromptRecord();
  bool failSave = false;
  Completer<void>? loadGate;

  @override
  Future<ReviewPromptRecord> load() async {
    await loadGate?.future;
    return record;
  }

  @override
  Future<void> save(ReviewPromptRecord record) async {
    if (failSave) throw StateError('save');
    this.record = record;
  }
}

class _Requester implements ReviewRequester {
  bool available = true;
  int requests = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<void> request() async => requests++;
}

void main() {
  const policy = ReviewPromptPolicy(
    minMoments: 2,
    cooldown: Duration(days: 30),
    maxRequests: 3,
  );

  group('ReviewPromptPolicy', () {
    ReviewPromptDecision evaluate({
      int moments = 2,
      int count = 0,
      DateTime? last,
      ReviewPromptPolicy policy = policy,
    }) => policy.evaluate(
      record: ReviewPromptRecord(requestCount: count, lastRequestedAt: last),
      momentCount: moments,
      now: _now,
    );

    test('よい体験が足りるまでは頼まない', () {
      expect(evaluate(moments: 1), ReviewPromptDecision.notEnoughMoments);
      expect(evaluate(moments: 2), ReviewPromptDecision.allowed);
    });

    test('上限の回数に達したら頼まない', () {
      expect(evaluate(count: 2), ReviewPromptDecision.allowed);
      expect(evaluate(count: 3), ReviewPromptDecision.limitReached);
    });

    test('上限が null なら回数では止めない', () {
      const unlimited = ReviewPromptPolicy(
        minMoments: 0,
        cooldown: Duration.zero,
      );
      expect(
        evaluate(count: 100, policy: unlimited),
        ReviewPromptDecision.allowed,
      );
    });

    test('間隔はちょうど空いた時点から頼める', () {
      final exact = _now.subtract(const Duration(days: 30));
      expect(evaluate(last: exact), ReviewPromptDecision.allowed);
      expect(
        evaluate(last: exact.add(const Duration(seconds: 1))),
        ReviewPromptDecision.coolingDown,
      );
    });

    test('前回が未来（時計が戻った）なら頼まない', () {
      expect(
        evaluate(last: _now.add(const Duration(days: 1))),
        ReviewPromptDecision.coolingDown,
      );
    });
  });

  group('任意の条件', () {
    ReviewPromptDecision evaluate(
      ReviewPromptPolicy policy, {
      ReviewPromptRecord record = const ReviewPromptRecord(),
      DateTime? firstUsedAt,
      DateTime? lastTroubleAt,
      String? version,
    }) => policy.evaluate(
      record: record,
      momentCount: 0,
      now: _now,
      firstUsedAt: firstUsedAt,
      lastTroubleAt: lastTroubleAt,
      version: version,
    );
    DateTime ago(Duration duration) => _now.subtract(duration);
    const day = Duration(days: 1);
    const second = Duration(seconds: 1);

    test('使い始めてからの期間がたつまで頼まない', () {
      const policy = ReviewPromptPolicy(
        minMoments: 0,
        cooldown: Duration.zero,
        minAge: day,
      );
      expect(evaluate(policy), ReviewPromptDecision.tooEarly);
      expect(
        evaluate(policy, firstUsedAt: ago(day - second)),
        ReviewPromptDecision.tooEarly,
      );
      expect(
        evaluate(policy, firstUsedAt: ago(day)),
        ReviewPromptDecision.allowed,
      );
    });

    test('よくない体験の直後は頼まない', () {
      const policy = ReviewPromptPolicy(
        minMoments: 0,
        cooldown: Duration.zero,
        troubleWindow: day,
      );
      expect(evaluate(policy), ReviewPromptDecision.allowed);
      expect(
        evaluate(policy, lastTroubleAt: ago(day - second)),
        ReviewPromptDecision.recentTrouble,
      );
      expect(
        evaluate(policy, lastTroubleAt: _now.add(day)),
        ReviewPromptDecision.recentTrouble,
      );
      expect(
        evaluate(policy, lastTroubleAt: ago(day)),
        ReviewPromptDecision.allowed,
      );
    });

    test('同じ版では 1 回だけ頼む', () {
      const policy = ReviewPromptPolicy(
        minMoments: 0,
        cooldown: Duration.zero,
        oncePerVersion: true,
      );
      final record = const ReviewPromptRecord().requestedAt(
        ago(day),
        version: '1',
      );
      expect(evaluate(policy, version: '1'), ReviewPromptDecision.allowed);
      expect(
        evaluate(policy, record: record, version: '1'),
        ReviewPromptDecision.sameVersion,
      );
      expect(
        evaluate(policy, record: record, version: '2'),
        ReviewPromptDecision.allowed,
      );
      expect(() => evaluate(policy), throwsArgumentError);
    });

    test('使わない条件の値は、渡しても判断に影響しない', () {
      const policy = ReviewPromptPolicy(minMoments: 0, cooldown: Duration.zero);
      expect(
        evaluate(
          policy,
          record: const ReviewPromptRecord(lastRequestedVersion: '1'),
          firstUsedAt: _now,
          lastTroubleAt: _now,
          version: '1',
        ),
        ReviewPromptDecision.allowed,
      );
    });
  });

  group('ReviewPrompter', () {
    late _Store store;
    late _Requester requester;
    late List<Object> errors;
    late ReviewPrompter prompter;

    setUp(() {
      store = _Store();
      requester = _Requester();
      errors = [];
      prompter = ReviewPrompter(
        policy: policy,
        store: store,
        requester: requester,
        clock: () => _now,
        onError: (e, _) => errors.add(e),
      );
    });

    test('頼んだら記録し、続けては頼まない', () async {
      expect(
        await prompter.maybeRequest(momentCount: 2),
        ReviewPromptOutcome.requested,
      );
      expect(
        store.record,
        ReviewPromptRecord(requestCount: 1, lastRequestedAt: _now),
      );
      expect(
        await prompter.maybeRequest(momentCount: 3),
        ReviewPromptOutcome.notAllowed,
      );
      expect(requester.requests, 1);
    });

    test('渡した条件の値で判断し、頼んだ版を記録する', () async {
      prompter = ReviewPrompter(
        policy: const ReviewPromptPolicy(
          minMoments: 0,
          cooldown: Duration.zero,
          minAge: Duration(days: 1),
          troubleWindow: Duration(days: 1),
          oncePerVersion: true,
        ),
        store: store,
        requester: requester,
        clock: () => _now,
      );
      Future<ReviewPromptOutcome> request({DateTime? trouble}) =>
          prompter.maybeRequest(
            momentCount: 0,
            firstUsedAt: _now.subtract(const Duration(days: 2)),
            lastTroubleAt: trouble,
            version: '1',
          );
      expect(await request(trouble: _now), ReviewPromptOutcome.notAllowed);
      expect(await request(), ReviewPromptOutcome.requested);
      expect(store.record.lastRequestedVersion, '1');
      expect(await request(), ReviewPromptOutcome.notAllowed);
    });

    test('頼めない端末では記録しない', () async {
      requester.available = false;
      expect(
        await prompter.maybeRequest(momentCount: 2),
        ReviewPromptOutcome.unavailable,
      );
      expect(store.record, const ReviewPromptRecord());
    });

    test('記録を保存できなければ頼まず、例外も投げない', () async {
      store.failSave = true;
      expect(
        await prompter.maybeRequest(momentCount: 2),
        ReviewPromptOutcome.failed,
      );
      expect(requester.requests, 0);
      expect(errors, hasLength(1));
    });

    test('同時に呼んでも 1 回だけ頼む', () async {
      store.loadGate = Completer();
      final first = prompter.maybeRequest(momentCount: 2);
      expect(
        await prompter.maybeRequest(momentCount: 2),
        ReviewPromptOutcome.busy,
      );
      store.loadGate!.complete();
      expect(await first, ReviewPromptOutcome.requested);
      expect(requester.requests, 1);
    });
  });
}
