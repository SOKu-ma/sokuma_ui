import 'package:flutter_test/flutter_test.dart';
import 'package:sokuma_kit/analytics.dart';

class _BrokenSink implements AnalyticsSink {
  // 同期の例外と、Future の失敗の両方を確かめる。
  @override
  Future<void> logEvent(String name, Map<String, Object> parameters) =>
      throw StateError('log');

  @override
  Future<void> setUserProperty(String name, String? value) =>
      Future.error(StateError('property'));

  @override
  Future<void> setCollectionEnabled(bool enabled) =>
      Future.error(StateError('enabled'));
}

void main() {
  late RecordingAnalyticsSink sink;
  setUp(() => sink = RecordingAnalyticsSink());

  test('setEnabled(true) を呼ぶまでは送らない', () async {
    final analytics = Analytics(sinks: [sink]);
    analytics.log(const AnalyticsEvent('test_event'));
    analytics.setUserProperty('test_property', 'a');
    expect(sink.events, isEmpty);
    expect(sink.userProperties, isEmpty);

    await analytics.setEnabled(true);
    analytics.log(const AnalyticsEvent('test_event'));
    analytics.setUserProperty('test_property', 'a');
    expect(sink.eventNames, ['test_event']);
    expect(sink.userProperties, {'test_property': 'a'});
  });

  test('止めた設定も送り先に伝え、以後は送らない', () async {
    final analytics = Analytics(sinks: [sink]);
    await analytics.setEnabled(false);
    expect(sink.collectionEnabled, isFalse);

    await analytics.setEnabled(true);
    expect(sink.collectionEnabled, isTrue);
    final stopping = analytics.setEnabled(false);
    analytics.log(const AnalyticsEvent('test_event'));
    await stopping;
    expect(sink.events, isEmpty);
  });

  test('null の引数は除いて送る', () async {
    final analytics = Analytics(sinks: [sink]);
    await analytics.setEnabled(true);
    analytics.log(const AnalyticsEvent('test_event', {'a': 1, 'b': null}));
    expect(sink.events.single.parameters, {'a': 1});
  });

  test('1 つの送り先が失敗しても、ほかには送る', () async {
    final errors = <Object>[];
    final analytics = Analytics(
      sinks: [_BrokenSink(), sink],
      onError: (e, _) => errors.add(e),
    );
    await analytics.setEnabled(true);
    analytics.log(const AnalyticsEvent('test_event'));
    analytics.setUserProperty('test_property', null);
    await pumpEventQueue();
    expect(sink.eventNames, ['test_event']);
    expect(sink.userProperties, {'test_property': null});
    expect(errors, hasLength(3));
  });
}
