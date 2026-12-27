// OS への聞き方：対象の人にだけ年齢層を求める。失敗しても例外を外へ出さない。

import 'package:sokuma_age/sokuma_age.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('age_range_signals');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Future<(AgeSignalAnswer, List<String>)> ask(
    Map<String, Object? Function()> replies, {
    TargetPlatform platform = TargetPlatform.android,
  }) async {
    final calls = <String>[];
    debugDefaultTargetPlatformOverride = platform;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'initialize') {
        expect((call.arguments as Map)['ageGates'], [13, 16, 18]);
      }
      return replies[call.method]?.call();
    });
    try {
      return (await PlatformAgeSignalSource().ask(), calls);
    } finally {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(channel, null);
    }
  }

  List<String> required() => ['declaredAgeRangeRequired'];

  test('対象でない人には、年齢層を求めない（確認画面の出る呼び出しをしない）', () async {
    for (final (platform, expected) in [
      (TargetPlatform.android, ['isEligibleForAgeFeatures']),
      (
        TargetPlatform.iOS,
        ['getRequiredRegulatoryFeatures', 'isEligibleForAgeFeatures'],
      ),
    ]) {
      final (answer, calls) = await ask({
        'getRequiredRegulatoryFeatures': () => <String>[],
        'isEligibleForAgeFeatures': () => false,
      }, platform: platform);
      expect(answer, AgeSignalAnswer.notRequired);
      expect(calls, expected);
    }
  });

  group('iPhone の対象の判定', () {
    Never fail(String code) => throw PlatformException(code: code);

    for (final (name, features, eligible, expected) in [
      (
        '決まりの一覧が空でも、対象の地域の人なら聞く',
        () => <String>[],
        () => true,
        AgeSignalAnswer.under13,
      ),
      (
        '一覧のない iOS 26.2・26.3 でも、対象の地域の人なら聞く',
        () => fail('UNSUPPORTED_PLATFORM'),
        () => true,
        AgeSignalAnswer.under13,
      ),
      (
        '一覧に年齢層の決まりがあれば、もう一方が失敗しても聞く',
        required,
        () => fail('API_ERROR'),
        AgeSignalAnswer.under13,
      ),
      (
        '一覧を取れず、対象の地域でもないときは、対象外と決めつけない',
        () => fail('API_ERROR'),
        () => false,
        AgeSignalAnswer.noAnswer,
      ),
      (
        '一覧が空で、地域の判定に失敗したときも、対象外と決めつけない',
        () => <String>[],
        () => fail('API_ERROR'),
        AgeSignalAnswer.noAnswer,
      ),
      (
        'どちらもない古い iOS は対象外',
        () => fail('UNSUPPORTED_PLATFORM'),
        () => fail('UNSUPPORTED_PLATFORM'),
        AgeSignalAnswer.notRequired,
      ),
    ]) {
      test(name, () async {
        final (answer, calls) = await ask({
          'getRequiredRegulatoryFeatures': features,
          'isEligibleForAgeFeatures': eligible,
          'requestAgeSignalsAccess': () => 'shared',
          'checkAgeSignals': () => {
            'status': 'supervised',
            'ageLower': 0,
            'ageUpper': 12,
          },
        }, platform: TargetPlatform.iOS);
        expect(answer, expected);
        expect(
          calls.contains('checkAgeSignals'),
          expected == AgeSignalAnswer.under13,
        );
      });
    }
  });

  for (final (lower, upper, expected) in [
    (0, 12, AgeSignalAnswer.under13),
    (0, 15, AgeSignalAnswer.under13),
    (13, 15, AgeSignalAnswer.thirteenOrOver),
    (16, 17, AgeSignalAnswer.thirteenOrOver),
    (18, null, AgeSignalAnswer.thirteenOrOver),
    (null, null, AgeSignalAnswer.noAnswer),
  ]) {
    test('対象の人：$lower〜$upper → ${expected.name}', () async {
      for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
        final (answer, _) = await ask({
          'getRequiredRegulatoryFeatures': required,
          'isEligibleForAgeFeatures': () => true,
          'requestAgeSignalsAccess': () => 'shared',
          'checkAgeSignals': () => {
            'status': 'supervised',
            'ageLower': lower,
            'ageUpper': upper,
          },
        }, platform: platform);
        expect(answer, expected);
      }
    });
  }

  test('対象の人が共有していない・未確認のときは、答えなし', () async {
    for (final status in ['notShared', 'verificationRequired', 'unknown']) {
      final (answer, calls) = await ask({
        'isEligibleForAgeFeatures': () => true,
        'requestAgeSignalsAccess': () => status,
      });
      expect(answer, AgeSignalAnswer.noAnswer);
      expect(calls, isNot(contains('checkAgeSignals')));
    }
  });

  test('iPhone の確認画面で断った・閉じたときは、答えなしと分ける', () async {
    for (final check in <Object? Function()>[
      () => {'status': 'declined', 'ageLower': null, 'ageUpper': null},
      () => throw PlatformException(code: 'USER_CANCELLED'),
    ]) {
      final (answer, _) = await ask({
        'getRequiredRegulatoryFeatures': required,
        'requestAgeSignalsAccess': () => 'shared',
        'checkAgeSignals': check,
      }, platform: TargetPlatform.iOS);
      expect(answer, AgeSignalAnswer.declined);
    }
  });

  test('対象と分かったあとの通信などの失敗は、断ったことにしない', () async {
    for (final code in ['NETWORK_ERROR', 'API_ERROR', 'API_NOT_AVAILABLE']) {
      final (answer, _) = await ask({
        'getRequiredRegulatoryFeatures': required,
        'requestAgeSignalsAccess': () => 'shared',
        'checkAgeSignals': () => throw PlatformException(code: code),
      }, platform: TargetPlatform.iOS);
      expect(answer, AgeSignalAnswer.noAnswer, reason: code);
    }
  });

  test('Google Play の失敗は答えなし（使えない環境だけ対象外）', () async {
    for (final (code, expected) in [
      ('UNSUPPORTED_PLATFORM', AgeSignalAnswer.notRequired),
      ('NETWORK_ERROR', AgeSignalAnswer.noAnswer),
      ('API_NOT_AVAILABLE', AgeSignalAnswer.noAnswer),
      ('PLAY_SERVICES_ERROR', AgeSignalAnswer.noAnswer),
    ]) {
      final (answer, _) = await ask({
        'isEligibleForAgeFeatures': () => throw PlatformException(code: code),
      });
      expect(answer, expected, reason: code);
    }
  });

  test('iPhone・Android 以外では聞かない', () async {
    final (answer, calls) = await ask({}, platform: TargetPlatform.macOS);
    expect(answer, AgeSignalAnswer.notRequired);
    expect(calls, isEmpty);
  });
}
