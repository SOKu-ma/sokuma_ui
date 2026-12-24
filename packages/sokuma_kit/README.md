# sokuma_kit

個人開発している Flutter アプリで共通に使う、**画面を含まない**機能のパッケージです。
見た目の部品は、同じリポジトリの [sokuma_ui](../../README.md) にあります。

| ライブラリ | 内容 |
| --- | --- |
| `review_prompt.dart` | レビューを頼む時期の判断（回数・間隔・上限・使い始めてからの期間・版・直前の失敗）と、OS への依頼 |
| `analytics.dart` | 計測イベントの送信口。送り先は差し替え可能 |
| `billing.dart` | RevenueCat を使った課金の状態・購入・復元 |

SDK のキー、商品やパッケージの識別子、権利の名前、イベント名、表示する文言は
このパッケージに含みません。すべてアプリ側から渡します。

## 導入方法

```yaml
dependencies:
  sokuma_kit:
    git:
      url: https://github.com/SOKu-ma/sokuma_ui.git
      path: packages/sokuma_kit
      ref: <タグかコミット> # 固定する
```

`in_app_review` と `purchases_flutter` に依存します。1 つの機能だけを使うアプリにも、
両方のネイティブ SDK が入ります。

## review_prompt

「よい体験」（保存した、共有したなど）が何かはアプリが決めて数えます。

```dart
final prompter = ReviewPrompter(
  policy: const ReviewPromptPolicy(
    minMoments: 5,
    cooldown: Duration(days: 90),
    maxRequests: 3,
  ),
  store: MyReviewPromptStore(), // ReviewPromptStore を実装する
  requester: const InAppReviewRequester(),
);

await prompter.maybeRequest(momentCount: count);
```

- 次の条件は、使うときだけ `ReviewPromptPolicy` に指定し、対応する値を `maybeRequest` に渡します。

  | 条件 | 渡す値 |
  | --- | --- |
  | `minAge`: 使い始めてからの期間 | `firstUsedAt` |
  | `troubleWindow`: 保存や通信の失敗などのあと、頼まない期間 | `lastTroubleAt` |
  | `oncePerVersion`: 同じ版では 1 回だけ | `version` |

- 例外は投げません。結果は `ReviewPromptOutcome`、失敗の内容は `onError` で受け取ります。
- `requested` は OS に頼んだという意味で、画面が出たかどうかは分かりません。

## analytics

```dart
final analytics = Analytics(sinks: [MyAnalyticsSink()]);

// 起動のたびに、true・false のどちらでも呼ぶ。呼ぶまでのイベントは捨てる。
await analytics.setEnabled(collectionAllowed);

analytics.log(const AnalyticsEvent('sample_event', {'source': 'sample'}));
```

計測サービスの SDK には依存していません（アプリごとに使うバージョンを選べるように
するため）。Firebase Analytics につなぐ場合の例です。

```dart
class FirebaseAnalyticsSink implements AnalyticsSink {
  final _firebase = FirebaseAnalytics.instance;

  @override
  Future<void> logEvent(String name, Map<String, Object> parameters) =>
      _firebase.logEvent(name: name, parameters: parameters);

  @override
  Future<void> setUserProperty(String name, String? value) =>
      _firebase.setUserProperty(name: name, value: value);

  @override
  Future<void> setCollectionEnabled(bool enabled) =>
      _firebase.setAnalyticsCollectionEnabled(enabled);
}
```

テストでは `RecordingAnalyticsSink` を渡し、`events` を確かめます。

## billing

```dart
final billing = BillingService(
  BillingConfig(
    apiKey: apiKey, // null か空なら、課金を使えない状態で動く
    plans: [
      BillingPlan(
        id: 'sample',
        packageId: 'sample_package',
        kind: BillingPlanKind.lifetime,
        entitlementIds: ['pro'],
      ),
    ],
  ),
);

billing.states.listen((state) => updateUi(state.isActive('pro')));
try {
  await billing.start();
} on BillingException {
  // オフラインなど。state は unknown のままなので、前回の状態を使う。
}

final result = await billing.purchase('sample');
if (result.unlocked) showThanks();
```

- 状態は「まだ読めていない」（`isKnown == false`）と「無料」を分けています。
- `purchase` と `restore` は例外を投げず、`BillingOutcome` で結果を返します。
  `start`・`refresh`・`offers` は失敗すると `BillingException` を投げます。
- 1 つのプランに複数の権利を付けられます。すべて有効になったときに `purchased` になります。
- テストでは `BillingGateway` を実装した偽物を `gateway` に渡します。

まだ対応していないこと: 契約中のプランの変更（Google Play での切り替えの指定）、
利用者 ID の紐付け（ログイン）、複数人で権利を分けるプランの管理。
