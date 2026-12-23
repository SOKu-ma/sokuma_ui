import 'review_prompt_policy.dart';

/// OS のレビュー画面を出す口。
abstract interface class ReviewRequester {
  /// この端末で頼めるか。
  Future<bool> isAvailable();

  /// レビュー画面を頼む。実際に出るかどうかは OS が決め、結果は分からない。
  Future<void> request();
}

/// 頼んだ記録の保存先。アプリが使っている保存の仕組みで実装する。
abstract interface class ReviewPromptStore {
  Future<ReviewPromptRecord> load();
  Future<void> save(ReviewPromptRecord record);
}

/// [ReviewPrompter.maybeRequest] の結果。
enum ReviewPromptOutcome {
  /// OS に頼んだ（画面が出たとは限らない）。
  requested,

  /// [ReviewPromptPolicy] の条件に合わなかった。
  notAllowed,

  /// この端末では頼めない。
  unavailable,

  /// ほかの依頼の途中だった。
  busy,

  /// 読み書きや OS の呼び出しに失敗した。
  failed,
}

/// 条件を確かめ、合っていればレビューを頼んで記録する。
///
/// 失敗しても例外は投げない（レビューの依頼でアプリの操作を止めないため）。
class ReviewPrompter {
  ReviewPrompter({
    required this.policy,
    required this.store,
    required this.requester,
    DateTime Function()? clock,
    this.onError,
  }) : _clock = clock ?? DateTime.now;

  final ReviewPromptPolicy policy;
  final ReviewPromptStore store;
  final ReviewRequester requester;
  final DateTime Function() _clock;

  /// 失敗の内容を受け取る（ログ用）。
  final void Function(Object error, StackTrace stackTrace)? onError;

  bool _running = false;

  /// [momentCount] は、アプリが数えた「よい体験」の回数。ほかの引数は
  /// [ReviewPromptPolicy.evaluate] と同じで、使う条件の分だけ渡す。
  Future<ReviewPromptOutcome> maybeRequest({
    required int momentCount,
    DateTime? firstUsedAt,
    DateTime? lastTroubleAt,
    String? version,
  }) async {
    if (_running) return ReviewPromptOutcome.busy;
    _running = true;
    try {
      final record = await store.load();
      final now = _clock();
      final decision = policy.evaluate(
        record: record,
        momentCount: momentCount,
        now: now,
        firstUsedAt: firstUsedAt,
        lastTroubleAt: lastTroubleAt,
        version: version,
      );
      if (decision != ReviewPromptDecision.allowed) {
        return ReviewPromptOutcome.notAllowed;
      }
      if (!await requester.isAvailable()) {
        return ReviewPromptOutcome.unavailable;
      }
      // 先に記録する。保存できない端末で、何度も頼み続けないようにするため。
      await store.save(record.requestedAt(now, version: version));
      await requester.request();
      return ReviewPromptOutcome.requested;
    } catch (error, stackTrace) {
      onError?.call(error, stackTrace);
      return ReviewPromptOutcome.failed;
    } finally {
      _running = false;
    }
  }
}
