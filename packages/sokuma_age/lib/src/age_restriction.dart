import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'age_signal.dart';

/// 13 歳未満かどうかを覚え、必要なときだけ OS に聞く。アプリに 1 つ。
///
/// - アプリの中で年齢を尋ねる画面は出さない。
/// - 答えが取れなければ何も止めず、次の起動でもう一度聞く。本人が共有を断ったときも
///   何も止めないが、確認の画面を何度も出さないよう [recheckInterval] のあいだ聞かない。
/// - 13 歳未満と分かったら [onUnder13] を呼ぶ（分析を止めるなど）。次の起動からは
///   [enforce] でもう一度呼ぶ。13 歳未満でなくなったら [onNoLongerUnder13] を呼ぶ。
/// - 年齢層は端末の中だけに置く。分析・クラッシュの記録・同期・バックアップには
///   入れない（法律と Google Play の規約で、ほかの用途に使えない）。バックアップが
///   設定を丸ごと拾うアプリでは、[preferenceKeys] を除くこと。
class AgeRestriction extends ChangeNotifier {
  AgeRestriction({
    required SharedPreferences preferences,
    required this._source,
    this.onUnder13 = const [],
    this.onNoLongerUnder13 = const [],
    DateTime Function()? now,
  }) : _preferences = preferences,
       _now = now ?? DateTime.now,
       _band = _read(() => preferences.getString(bandPreferenceKey)),
       _answeredAt = _read(() => preferences.getInt(answeredAtPreferenceKey));

  /// OS から受け取った年齢層（`under_13` か `13_or_over`）。
  static const bandPreferenceKey = 'age_signal_band_v1';

  /// 年齢層を受け取った、または共有を断った日時（ミリ秒）。
  static const answeredAtPreferenceKey = 'age_signal_answered_at_v1';

  /// この仕組みが使う設定のキー。端末の外へ出さない。
  static const preferenceKeys = {bandPreferenceKey, answeredAtPreferenceKey};

  /// 答えを覚えておく期間。過ぎたら聞き直す。誕生日を過ぎた人を元に戻すためと、
  /// バックアップから戻した別の端末で、前の持ち主の答えを使い続けないため。
  static const recheckInterval = Duration(days: 30);

  /// 1 つの処理を待つ上限（終わらない処理で、起動や画面の切り替えを止めない）。
  static const stepTimeout = Duration(seconds: 10);

  static const _under13 = 'under_13';
  static const _thirteenOrOver = '13_or_over';

  final SharedPreferences _preferences;
  final AgeSignalSource _source;
  final DateTime Function() _now;

  /// 13 歳未満と分かったとき（と、その後の起動のたびの [enforce]）に呼ぶ処理。
  /// 1 つが失敗しても、ほかは止めずに呼ぶ。
  final List<Future<void> Function()> onUnder13;

  /// 13 歳未満でなくなったとき（聞き直しで 13 歳以上・開発者向けの [reset]）に呼ぶ処理。
  /// 渡さなければ、止めたものは次の起動で戻る。
  final List<Future<void> Function()> onNoLongerUnder13;

  String? _band;
  int? _answeredAt;
  Future<void>? _refreshing;

  bool get isUnder13 => _band == _under13;

  /// 前の答えが 13 歳未満なら、[onUnder13] をもう一度呼ぶ。起動のたびに、分析などの
  /// 用意ができたあとで呼ぶ（前回、止める途中でアプリが終わっていても漏らさないため）。
  Future<void> enforce() async {
    if (isUnder13) await _run(onUnder13);
  }

  /// 必要なら OS に聞く。OS が確認の画面を重ねることがあるため、最初の画面が
  /// 出たあとに、起動のたびに呼ぶ（待たなくてよい）。
  Future<void> refresh() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<void> _refresh() async {
    if (_hasFreshAnswer) return;
    AgeSignalAnswer answer;
    try {
      answer = await _source.ask();
    } on Object catch (error) {
      debugPrint('[AgeRestriction] ask failed: ${error.runtimeType}');
      answer = AgeSignalAnswer.noAnswer;
    }
    await apply(answer);
  }

  bool get _hasFreshAnswer {
    final answeredAt = _answeredAt;
    if (answeredAt == null) return false;
    final elapsed = _now().difference(
      DateTime.fromMillisecondsSinceEpoch(answeredAt),
    );
    return elapsed.abs() < recheckInterval;
  }

  /// 答えを反映して覚える。対象外・答えなしのときは、何も変えず何も覚えない。
  /// 断ったときは、年齢層はそのままで、聞いた日時だけを覚える。
  /// 開発者向けの画面からも呼ぶ。
  Future<void> apply(AgeSignalAnswer answer) async {
    final band = switch (answer) {
      AgeSignalAnswer.notRequired || AgeSignalAnswer.noAnswer => null,
      AgeSignalAnswer.declined => _band,
      AgeSignalAnswer.under13 => _under13,
      AgeSignalAnswer.thirteenOrOver => _thirteenOrOver,
    };
    if (band == null && answer != AgeSignalAnswer.declined) return;
    final wasUnder13 = isUnder13;
    // 止める処理や保存を待つあいだにも送らないよう、先に切り替える。
    _band = band;
    _answeredAt = _now().millisecondsSinceEpoch;
    // 止める処理より先に保存する（途中で終わっても、次の起動では最初から止まる）。
    await _save();
    await _changed(wasUnder13);
  }

  /// 開発者向け：まだ聞いていない状態に戻す。
  Future<void> reset() async {
    final wasUnder13 = isUnder13;
    _band = null;
    _answeredAt = null;
    for (final key in preferenceKeys) {
      await _quietly(() => _preferences.remove(key));
    }
    await _changed(wasUnder13);
  }

  Future<void> _changed(bool wasUnder13) async {
    if (isUnder13 == wasUnder13) return;
    await _run(isUnder13 ? onUnder13 : onNoLongerUnder13);
    notifyListeners();
  }

  Future<void> _save() async {
    final band = _band;
    final answeredAt = _answeredAt;
    await _quietly(() async {
      if (band != null) await _preferences.setString(bandPreferenceKey, band);
      if (answeredAt != null) {
        await _preferences.setInt(answeredAtPreferenceKey, answeredAt);
      }
    });
  }

  static Future<void> _run(List<Future<void> Function()> steps) => Future.wait([
    for (final step in steps) _quietly(() => step().timeout(stepTimeout)),
  ]);

  /// 失敗しても止めない。保存できなくても、この起動の間は効かせる（次の起動でまた聞く）。
  static Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error) {
      debugPrint('[AgeRestriction] failed: ${error.runtimeType}');
    }
  }

  static T? _read<T>(T? Function() read) {
    try {
      return read();
    } on Object {
      // 型が違うなど。まだ聞いていないのと同じ（起動は止めない）。
      return null;
    }
  }
}
