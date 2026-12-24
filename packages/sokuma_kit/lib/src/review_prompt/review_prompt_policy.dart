/// これまでにレビューを頼んだ記録。保存の方法はアプリ側で決める。
class ReviewPromptRecord {
  const ReviewPromptRecord({
    this.requestCount = 0,
    this.lastRequestedAt,
    this.lastRequestedVersion,
  }) : assert(requestCount >= 0);

  /// これまでに頼んだ回数。
  final int requestCount;

  /// 最後に頼んだ日時。まだなら null。
  final DateTime? lastRequestedAt;

  /// 最後に頼んだときのアプリの版。まだか、版を渡していなければ null。
  final String? lastRequestedVersion;

  /// [at] に、版 [version] で頼んだあとの記録。
  ReviewPromptRecord requestedAt(DateTime at, {String? version}) =>
      ReviewPromptRecord(
        requestCount: requestCount + 1,
        lastRequestedAt: at,
        lastRequestedVersion: version ?? lastRequestedVersion,
      );

  @override
  bool operator ==(Object other) =>
      other is ReviewPromptRecord &&
      other.requestCount == requestCount &&
      other.lastRequestedAt == lastRequestedAt &&
      other.lastRequestedVersion == lastRequestedVersion;

  @override
  int get hashCode =>
      Object.hash(requestCount, lastRequestedAt, lastRequestedVersion);
}

/// 今レビューを頼んでよいかの判断。
enum ReviewPromptDecision {
  /// 頼んでよい。
  allowed,

  /// よい体験の回数がまだ足りない。
  notEnoughMoments,

  /// 使い始めてから、まだ日が浅い。
  tooEarly,

  /// 直前に失敗などのよくない体験があった。
  recentTrouble,

  /// この版ではもう頼んだ。
  sameVersion,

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
    this.minAge = Duration.zero,
    this.troubleWindow = Duration.zero,
    this.oncePerVersion = false,
  }) : assert(minMoments >= 0),
       assert(maxRequests == null || maxRequests >= 0);

  /// よい体験がこの回数になるまでは頼まない。
  final int minMoments;

  /// 前に頼んでから、次に頼むまでに空ける期間。
  final Duration cooldown;

  /// 頼む回数の上限。null なら上限なし（OS 側の制限だけになる）。
  final int? maxRequests;

  /// 使い始めてから、この期間がたつまでは頼まない。
  final Duration minAge;

  /// よくない体験（保存や通信の失敗など）のあと、この期間は頼まない。
  final Duration troubleWindow;

  /// 同じ版では 1 回だけにするか。
  final bool oncePerVersion;

  /// [firstUsedAt] は使い始めた日時。[minAge] を使うのに null なら、まだ頼まない。
  /// [lastTroubleAt] は最後のよくない体験の日時で、なければ null。
  /// [version] は今のアプリの版で、[oncePerVersion] を使うなら必ず渡す。
  ReviewPromptDecision evaluate({
    required ReviewPromptRecord record,
    required int momentCount,
    required DateTime now,
    DateTime? firstUsedAt,
    DateTime? lastTroubleAt,
    String? version,
  }) {
    if (oncePerVersion && version == null) {
      throw ArgumentError.notNull('version');
    }
    if (momentCount < minMoments) return ReviewPromptDecision.notEnoughMoments;
    // 端末の時計が戻って過去の日時が未来になったときは、どの条件も頼まない側に倒れる。
    if (minAge > Duration.zero &&
        (firstUsedAt == null || now.difference(firstUsedAt) < minAge)) {
      return ReviewPromptDecision.tooEarly;
    }
    if (troubleWindow > Duration.zero &&
        lastTroubleAt != null &&
        now.difference(lastTroubleAt) < troubleWindow) {
      return ReviewPromptDecision.recentTrouble;
    }
    if (oncePerVersion && record.lastRequestedVersion == version) {
      return ReviewPromptDecision.sameVersion;
    }
    final max = maxRequests;
    if (max != null && record.requestCount >= max) {
      return ReviewPromptDecision.limitReached;
    }
    final last = record.lastRequestedAt;
    if (last != null && now.difference(last) < cooldown) {
      return ReviewPromptDecision.coolingDown;
    }
    return ReviewPromptDecision.allowed;
  }
}
