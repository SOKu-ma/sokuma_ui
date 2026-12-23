import 'analytics.dart';

/// 送られた内容を覚えておくだけの送り先。テストや開発中の確認に使う。
class RecordingAnalyticsSink implements AnalyticsSink {
  final List<AnalyticsEvent> events = [];
  final Map<String, String?> userProperties = {};

  /// 最後に渡された設定。まだ呼ばれていなければ null。
  bool? collectionEnabled;

  Iterable<String> get eventNames => events.map((event) => event.name);

  @override
  Future<void> logEvent(String name, Map<String, Object> parameters) async =>
      events.add(AnalyticsEvent(name, parameters));

  @override
  Future<void> setUserProperty(String name, String? value) async =>
      userProperties[name] = value;

  @override
  Future<void> setCollectionEnabled(bool enabled) async =>
      collectionEnabled = enabled;
}
