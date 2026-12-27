import 'package:age_range_signals/age_range_signals.dart';
import 'package:flutter/foundation.dart';

import 'age_signal.dart';

/// Apple の Declared Age Range と、Google の Play Age Signals に聞く。
///
/// iOS は Xcode 26.4 以降でビルドする。それより古い SDK では、部品が「対象外」と
/// 同じ扱いになり、エラーも出ずに一度も聞かない。アプリの entitlements に
/// `com.apple.developer.declared-age-range` が要る。
class PlatformAgeSignalSource implements AgeSignalSource {
  PlatformAgeSignalSource({
    AgeRangeSignals? signals,
    this.obligationTimeout = const Duration(seconds: 10),
  }) : _signals = signals ?? AgeRangeSignals.instance;

  final AgeRangeSignals _signals;

  /// 「対象の人か」の確認を待つ上限。画面は出ないので、長くは待たない。
  final Duration obligationTimeout;

  /// 州の法律の区切り（13 歳未満・13〜15 歳・16〜17 歳・18 歳以上）。
  /// Apple の決まりで、区切りは 2 歳以上離す。
  static const ageGates = [13, 16, 18];

  @override
  Future<AgeSignalAnswer> ask() async {
    final supported =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (!supported) return AgeSignalAnswer.notRequired;
    try {
      // 先に「対象の人か」だけを聞く。対象でない人に求めると OS の確認の画面が
      // 出ることがあり、州の法律でも必要のない人に求めてはいけない。
      if (!await _isRequired()) return AgeSignalAnswer.notRequired;
      await _signals.initialize(ageGates: ageGates);
      final access = await _signals.requestAgeSignalsAccess();
      // Android の notShared・verificationRequired もここ。聞くのは共有が必須の人だけで、
      // その人には確認の画面が出ないため、断ったとは見なさず次の起動で聞き直す。
      // （iPhone はいつも shared）
      if (access != AgeSignalsAccessStatus.shared) {
        return AgeSignalAnswer.noAnswer;
      }
      final result = await _signals.checkAgeSignals();
      if (result.status == AgeSignalsStatus.declined) {
        return AgeSignalAnswer.declined;
      }
      return ageSignalAnswerFromRange(
        lower: result.ageLower,
        upper: result.ageUpper,
      );
    } on UnsupportedPlatformException {
      // 仕組みのない古い OS（iOS 26.2 より前など）。
      return AgeSignalAnswer.notRequired;
    } on UserCancelledException {
      // iPhone の確認の画面を閉じた・年齢層の共有の設定を断った。
      return AgeSignalAnswer.declined;
    } on AgeSignalsException catch (error) {
      debugPrint('[AgeSignal] ${error.code}');
      return AgeSignalAnswer.noAnswer;
    } on Object catch (error) {
      // 待ちきれなかった・想定外の失敗。対象外と決めつけず、次の起動で聞き直す。
      debugPrint('[AgeSignal] failed: ${error.runtimeType}');
      return AgeSignalAnswer.noAnswer;
    }
  }

  /// この人に年齢層を求める決まりがあるか。
  ///
  /// iOS では 2 つに聞く。決まりの種類の一覧（iOS 26.4 以降）は、新しい法律の分が
  /// 空で返ることがあり、そのときも「対象の地域の人か」（iOS 26.2 以降）が true なら
  /// 対応が要ると Apple が案内している。どちらかが当てはまれば対象とする。
  /// Android ではどちらも Google Play の同じ答えなので、1 回で済ませる。
  Future<bool> _isRequired() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return _signals.isEligibleForAgeFeatures().timeout(obligationTimeout);
    }
    Object? failure;
    try {
      final required = await _signals.getRequiredRegulatoryFeatures().timeout(
        obligationTimeout,
      );
      if (required.contains(AgeRegulatoryFeature.declaredAgeRangeRequired)) {
        return true;
      }
    } on UnsupportedPlatformException {
      // iOS 26.4 より前。もう一方だけで決める。
    } on Object catch (error) {
      failure = error;
    }
    if (await _signals.isEligibleForAgeFeatures().timeout(obligationTimeout)) {
      return true;
    }
    // 片方が答えられなかったときは、対象外と決めつけない（次の起動で聞き直す）。
    if (failure != null) {
      throw const AgeSignalsException('Obligation could not be checked');
    }
    return false;
  }
}
