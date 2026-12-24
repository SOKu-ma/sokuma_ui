import 'dart:async';

/// 計測の送り先。アプリが使う計測サービスの SDK で実装する。
abstract interface class AnalyticsSink {
  Future<void> logEvent(String name, Map<String, Object> parameters);

  /// [value] が null なら、その属性を消す。
  Future<void> setUserProperty(String name, String? value);

  /// SDK 自身の自動収集も含めて、送信を許す／止める。
  Future<void> setCollectionEnabled(bool enabled);
}

/// 送るイベント。名前と引数の一覧はアプリ側で定義する。
class AnalyticsEvent {
  const AnalyticsEvent(this.name, [this.parameters = const {}]);

  final String name;

  /// 値が null の引数は送らない。
  final Map<String, Object?> parameters;

  @override
  String toString() => 'AnalyticsEvent($name, $parameters)';
}

/// 計測の入口。アプリの中では、送り先の SDK を直接呼ばずにここを通す。
///
/// - 最初は止まっている。起動時に [setEnabled] を呼ぶまで、イベントは送らずに捨てる。
/// - 送り先の失敗は [onError] に渡すだけで、呼び出し側には投げない。
class Analytics {
  Analytics({required Iterable<AnalyticsSink> sinks, this.onError})
    : _sinks = List.unmodifiable(sinks);

  final List<AnalyticsSink> _sinks;

  /// 失敗の内容を受け取る（ログ用）。
  final void Function(Object error, StackTrace stackTrace)? onError;

  bool _enabled = false;
  bool get enabled => _enabled;

  /// 送信を許す／止める。SDK 側に前回の設定が残ることがあるので、起動のたびに
  /// true・false のどちらでも呼ぶ。
  Future<void> setEnabled(bool enabled) async {
    // 止めるときは、送り先の処理を待たずにすぐ止める。
    _enabled = enabled;
    await _forEach((sink) => sink.setCollectionEnabled(enabled));
  }

  /// イベントを送る。画面の動きを待たせないよう、完了は待たない。
  void log(AnalyticsEvent event) {
    if (!_enabled) return;
    final parameters = Map<String, Object>.unmodifiable({
      for (final MapEntry(:key, :value) in event.parameters.entries)
        key: ?value,
    });
    unawaited(_forEach((sink) => sink.logEvent(event.name, parameters)));
  }

  void setUserProperty(String name, String? value) {
    if (!_enabled) return;
    unawaited(_forEach((sink) => sink.setUserProperty(name, value)));
  }

  /// 1 つの送り先が失敗しても、ほかの送り先には送る。
  Future<void> _forEach(Future<void> Function(AnalyticsSink sink) send) =>
      Future.wait([for (final sink in _sinks) _guard(() => send(sink))]);

  Future<void> _guard(Future<void> Function() send) async {
    try {
      await send();
    } catch (error, stackTrace) {
      onError?.call(error, stackTrace);
    }
  }
}
