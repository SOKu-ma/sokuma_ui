/// OS に年齢層を聞いた結果。
enum AgeSignalAnswer {
  /// 対象の人ではない（年齢層は求めていない）。古い OS もここ。
  notRequired,

  /// 対象だが、答えが返らなかった（通信できない・年齢の確認がまだなど）。
  noAnswer,

  /// 対象の人（または保護者）が、確認の画面で共有を断った。
  declined,

  under13,
  thirteenOrOver,
}

/// OS に年齢層を聞く窓口。
abstract interface class AgeSignalSource {
  /// OS が対象と返した人にだけ年齢層を求める。失敗しても例外は外へ出さない。
  Future<AgeSignalAnswer> ask();
}

/// OS が返した範囲から、13 歳未満かを決める。
///
/// [lower] がなく [upper] だけのときは、一番下の区切り（13 歳）より下。
/// 区切りは地域によって指定と変わることがあるため、13 歳をまたぐ範囲は、
/// 情報を送らない側に倒して 13 歳未満として扱う。どちらもなければ、答えなし。
AgeSignalAnswer ageSignalAnswerFromRange({int? lower, int? upper}) {
  if (lower == null && upper == null) return AgeSignalAnswer.noAnswer;
  return (lower ?? 0) < 13
      ? AgeSignalAnswer.under13
      : AgeSignalAnswer.thirteenOrOver;
}
