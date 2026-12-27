# sokuma_age

個人開発している Flutter アプリで共通に使う、**OS から年齢層を受け取り、13 歳未満の人に機能を止める**
仕組みです。カリフォルニア州の AB 1043（2027-01-01 施行）など、年齢層の受け取りを開発者に求める
法律に合わせます。画面は含みません。

- 年齢層は OS（Apple の Declared Age Range・Google の Play Age Signals）に聞きます。アプリの中で年齢を尋ねる画面は出しません。
- 聞くのは、OS が「この人は対象」と返したときだけです。
- 答えが取れないとき（対象外の地域・古い OS・エラー）は何も止めず、次の起動でもう一度聞きます。
- 答えと、本人が共有を断ったことは 30 日覚えます（確認の画面を何度も出さないため）。
- 何を止めるか（分析・共有・問い合わせなど）は、アプリが決めて渡します。

`age_range_signals` に依存するため、Flutter 3.47 以上・Android の minSdk 24 以上が要ります。
sokuma_kit とは別のパッケージなので、sokuma_kit だけを使うアプリには入りません。

## 導入方法

```yaml
dependencies:
  sokuma_age:
    git:
      url: https://github.com/SOKu-ma/sokuma_ui.git
      path: packages/sokuma_age
      ref: <コミット> # 固定する
```

iOS:

- `Runner.entitlements` に `com.apple.developer.declared-age-range` を `true` で足し、App ID に「Declared Age Range」を付けます。
- Xcode 26.4 以降でビルドします。古い SDK では、エラーも出ずに一度も聞きません。

## 使い方

```dart
final prefs = await SharedPreferences.getInstance();
final ageRestriction = AgeRestriction(
  preferences: prefs,
  source: PlatformAgeSignalSource(),
  onUnder13: [stopAnalytics, stopSharing],
  // 渡さなければ、止めたものは次の起動で戻る
  onNoLongerUnder13: [resumeSharing],
);

// 前に 13 歳未満と受け取っていれば、分析などを始めずに起動する
await initializeAnalytics(enabled: !ageRestriction.isUnder13);
// 前回止める途中で終わっていても、やり直す
await ageRestriction.enforce();

runApp(MyApp(ageRestriction: ageRestriction));
// OS が確認の画面を重ねることがあるので、最初の画面が出てから裏で聞く
WidgetsBinding.instance.addPostFrameCallback(
  (_) => unawaited(ageRestriction.refresh()),
);
```

- `AgeRestriction` は `ChangeNotifier` です。画面の出し分けは `isUnder13` と通知で行います。
- 年齢層は端末の中だけに置きます。設定を丸ごとバックアップ・同期するアプリでは、`AgeRestriction.preferenceKeys` を除いてください。
- 開発者向けの画面では、`apply(AgeSignalAnswer.under13)` で 13 歳未満の動きに、`reset()` でまだ聞いていない状態に戻せます。
