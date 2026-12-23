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
