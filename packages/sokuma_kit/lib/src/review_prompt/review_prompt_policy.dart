/// これまでにレビューを頼んだ記録。保存の方法はアプリ側で決める。
class ReviewPromptRecord {
  const ReviewPromptRecord({this.requestCount = 0, this.lastRequestedAt})
    : assert(requestCount >= 0);

  /// これまでに頼んだ回数。
  final int requestCount;

  /// 最後に頼んだ日時。まだなら null。
  final DateTime? lastRequestedAt;

  /// [at] に頼んだあとの記録。
  ReviewPromptRecord requestedAt(DateTime at) =>
      ReviewPromptRecord(requestCount: requestCount + 1, lastRequestedAt: at);

  @override
  bool operator ==(Object other) =>
      other is ReviewPromptRecord &&
      other.requestCount == requestCount &&
      other.lastRequestedAt == lastRequestedAt;

  @override
  int get hashCode => Object.hash(requestCount, lastRequestedAt);
}

/// 今レビューを頼んでよいかの判断。
enum ReviewPromptDecision {
  /// 頼んでよい。
  allowed,

  /// よい体験の回数がまだ足りない。
  notEnoughMoments,

  /// 頼む回数の上限に達した。
  limitReached,

  /// 前に頼んでから、まだ間が空いていない。
  coolingDown,
}

/// レビューを頼む条件。値はすべてアプリ側から渡す。
///
/// 「よい体験」（moment）が何か（記録を保存した、共有したなど）はアプリが決めて数える。
class ReviewPromptPolicy {
  const ReviewPromptPolicy({
    required this.minMoments,
    required this.cooldown,
    this.maxRequests,
  }) : assert(minMoments >= 0),
       assert(maxRequests == null || maxRequests >= 0);

  /// よい体験がこの回数になるまでは頼まない。
  final int minMoments;

  /// 前に頼んでから、次に頼むまでに空ける期間。
  final Duration cooldown;

  /// 頼む回数の上限。null なら上限なし（OS 側の制限だけになる）。
  final int? maxRequests;

  ReviewPromptDecision evaluate({
    required ReviewPromptRecord record,
    required int momentCount,
    required DateTime now,
  }) {
    if (momentCount < minMoments) return ReviewPromptDecision.notEnoughMoments;
    final max = maxRequests;
    if (max != null && record.requestCount >= max) {
      return ReviewPromptDecision.limitReached;
    }
    // 端末の時計が戻って前回が未来になったときも、頼まない側に倒れる。
    final last = record.lastRequestedAt;
    if (last != null && now.difference(last) < cooldown) {
      return ReviewPromptDecision.coolingDown;
    }
    return ReviewPromptDecision.allowed;
  }
}
