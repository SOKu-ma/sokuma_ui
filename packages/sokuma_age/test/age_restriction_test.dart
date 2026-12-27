// 年齢層をいつ聞き、答えをどう覚え、いつ止める処理を呼ぶか。

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sokuma_age/sokuma_age.dart';

class _FakeSource implements AgeSignalSource {
  _FakeSource(this.answer);

  AgeSignalAnswer answer;
  Object? error;
  int asks = 0;

  @override
  Future<AgeSignalAnswer> ask() async {
    asks++;
    final e = error;
    if (e != null) throw e;
    return answer;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;
  late DateTime now;
  late int stops;
  late int resumes;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    now = DateTime(2027, 1, 2);
    stops = 0;
    resumes = 0;
  });

  // 作り直すたびに、アプリの起動1回分にあたる。
  AgeRestriction launch(
    AgeSignalSource source, {
    List<Future<void> Function()>? onUnder13,
  }) => AgeRestriction(
    preferences: preferences,
    source: source,
    onUnder13: onUnder13 ?? [() async => stops++],
    onNoLongerUnder13: [() async => resumes++],
    now: () => now,
  );

  group('範囲から13歳未満かを決める', () {
    for (final (lower, upper, expected) in [
      (null, null, AgeSignalAnswer.noAnswer),
      (null, 12, AgeSignalAnswer.under13),
      (0, 12, AgeSignalAnswer.under13),
      (10, 14, AgeSignalAnswer.under13),
      (13, 15, AgeSignalAnswer.thirteenOrOver),
      (18, null, AgeSignalAnswer.thirteenOrOver),
    ]) {
      test('$lower〜$upper → ${expected.name}', () {
        expect(ageSignalAnswerFromRange(lower: lower, upper: upper), expected);
      });
    }
  });

  test('対象外・答えなし・失敗のときは何も止めず、覚えず、次の起動でまた聞く', () async {
    final source = _FakeSource(AgeSignalAnswer.notRequired);
    await launch(source).refresh();
    source.answer = AgeSignalAnswer.noAnswer;
    await launch(source).refresh();
    source.error = StateError('offline');
    final restriction = launch(source);
    await restriction.refresh();

    expect(source.asks, 3);
    expect(restriction.isUnder13, isFalse);
    expect(stops, 0);
    expect(preferences.getKeys(), isEmpty);
  });

  test('13歳未満と分かったら分析を止め、次の起動では最初から止まっている', () async {
    final source = _FakeSource(AgeSignalAnswer.under13);
    final restriction = launch(source);
    var notified = 0;
    restriction.addListener(() => notified++);
    await restriction.refresh();
    expect(restriction.isUnder13, isTrue);
    expect(notified, 1);
    expect(stops, 1);

    final next = launch(source);
    expect(next.isUnder13, isTrue);
    await next.enforce();
    expect(stops, 2);
    await next.refresh();
    expect(source.asks, 1, reason: '30日以内は聞き直さない');
  });

  test('止める処理が失敗しても、答えは覚えて次の起動でやり直す', () async {
    final source = _FakeSource(AgeSignalAnswer.under13);
    final restriction = launch(
      source,
      onUnder13: [() async => throw StateError('firebase')],
    );
    await restriction.refresh();
    expect(restriction.isUnder13, isTrue);

    await launch(source).enforce();
    expect(stops, 1);
  });

  test('13歳以上なら何も止めず、30日は聞き直さない', () async {
    final source = _FakeSource(AgeSignalAnswer.thirteenOrOver);
    await launch(source).refresh();
    now = now.add(const Duration(days: 29));
    final next = launch(source);
    await next.enforce();
    await next.refresh();
    expect(source.asks, 1);
    expect(next.isUnder13, isFalse);
    expect(stops, 0);
  });

  test('30日たったら聞き直す。答えがなければ止めたまま、13歳以上なら解く', () async {
    final source = _FakeSource(AgeSignalAnswer.under13);
    await launch(source).refresh();

    now = now.add(const Duration(days: 30));
    source.answer = AgeSignalAnswer.noAnswer;
    final next = launch(source);
    await next.refresh();
    expect(next.isUnder13, isTrue);

    source.answer = AgeSignalAnswer.thirteenOrOver;
    await next.refresh();
    expect(next.isUnder13, isFalse);
    expect(source.asks, 3);
  });

  test('共有を断ったら何も止めず、30日は聞かない。過ぎたら聞き直す', () async {
    final source = _FakeSource(AgeSignalAnswer.declined);
    await launch(source).refresh();
    now = now.add(const Duration(days: 29));
    final next = launch(source);
    await next.refresh();
    expect(source.asks, 1);
    expect(next.isUnder13, isFalse);
    expect(stops, 0);

    now = now.add(const Duration(days: 1));
    source.answer = AgeSignalAnswer.under13;
    final last = launch(source);
    await last.refresh();
    expect(source.asks, 2);
    expect(last.isUnder13, isTrue);
  });

  test('13歳未満と分かったあとで断っても、止めたまま', () async {
    final source = _FakeSource(AgeSignalAnswer.under13);
    await launch(source).refresh();
    now = now.add(const Duration(days: 30));
    source.answer = AgeSignalAnswer.declined;
    await launch(source).refresh();

    final next = launch(source);
    await next.refresh();
    expect(next.isUnder13, isTrue);
    expect(source.asks, 2);
  });

  test('同時に呼んでも、聞くのは1回だけ', () async {
    final source = _FakeSource(AgeSignalAnswer.noAnswer);
    final restriction = launch(source);
    await Future.wait([restriction.refresh(), restriction.refresh()]);
    expect(source.asks, 1);
  });

  test('止める処理は1つずつ独立して呼び、終わってから画面へ伝える', () async {
    final order = <String>[];
    final slow = Completer<void>();
    final restriction = launch(
      _FakeSource(AgeSignalAnswer.under13),
      onUnder13: [
        () async => throw StateError('first'),
        () async {
          await slow.future;
          order.add('stopped');
        },
      ],
    );
    restriction.addListener(() => order.add('notified'));
    final applying = restriction.refresh();
    await Future<void>.delayed(Duration.zero);
    expect(restriction.isUnder13, isTrue, reason: '止める処理を待つあいだも、送らない側にいる');
    expect(order, isEmpty);
    slow.complete();
    await applying;
    expect(order, ['stopped', 'notified']);
  });

  test('13歳以上に変わったときと開発者向けに戻したときだけ、戻す処理を呼ぶ', () async {
    final restriction = launch(_FakeSource(AgeSignalAnswer.noAnswer));
    await restriction.apply(AgeSignalAnswer.thirteenOrOver);
    expect(resumes, 0, reason: '13歳未満ではなかった');
    await restriction.apply(AgeSignalAnswer.under13);
    await restriction.apply(AgeSignalAnswer.thirteenOrOver);
    expect(resumes, 1);
    await restriction.apply(AgeSignalAnswer.under13);
    await restriction.reset();
    expect(resumes, 2);
    expect(stops, 2);
  });

  test('開発者向けに戻すと、まだ聞いていない状態になる', () async {
    final restriction = launch(_FakeSource(AgeSignalAnswer.noAnswer));
    await restriction.apply(AgeSignalAnswer.under13);
    await restriction.reset();
    expect(restriction.isUnder13, isFalse);
    expect(preferences.getKeys(), isEmpty);
  });

  test('覚える設定のキーは preferenceKeys のものだけ', () async {
    final restriction = launch(_FakeSource(AgeSignalAnswer.under13));
    await restriction.refresh();
    expect(preferences.getKeys(), AgeRestriction.preferenceKeys);
  });

  test('保存できない・読めない値でも、起動を止めない', () async {
    SharedPreferences.setMockInitialValues({
      AgeRestriction.bandPreferenceKey: 1,
      AgeRestriction.answeredAtPreferenceKey: 'x',
    });
    preferences = await SharedPreferences.getInstance();
    final source = _FakeSource(AgeSignalAnswer.notRequired);
    final restriction = launch(source);
    expect(restriction.isUnder13, isFalse);
    await restriction.refresh();
    expect(source.asks, 1);
  });
}
