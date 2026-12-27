# sokuma_ui

個人開発している複数の Flutter アプリで、見た目と操作感をそろえるためのデザインシステムです。

## このパッケージについて

- **自分のアプリ用に育てているもの**です。汎用 UI ライブラリを目指してはおらず、
  部品は実際のアプリで必要になったものだけを追加します。
- **破壊的変更がありえます。** バージョンが 1.0 未満のあいだは、マイナーバージョンでも
  API が変わることがあります。利用する側では `ref` でコミットを固定してください。
- pub.dev には公開していません。git 依存で利用します。

## 含まれるもの

複数のアプリで重複していた配色・余白・部品を集約したものです。

### トークン

| 名前 | 内容 |
| --- | --- |
| `SkColors` | 既定シード色、success / warning / error、プレミアム用ゴールド |
| `SkGrays` | iOS システムグレー（gray6〜gray / darkGray6〜darkGray2）と ink |
| `SkSpacing` | 余白 xxs 2 / xs 4 / sm 8 / md 12 / lg 16 / xl 20 / xxl 24 / xxxl 32 |
| `SkRadius` | 角丸 xs 4 / sm 8 / md 12 / lg 16 / xl 20 / full、`sheetTop` |
| `SkTextStyles` | headline / title / subtitle / body / label / caption / numeric（等幅数字） |

### テーマ

| 名前 | 内容 |
| --- | --- |
| `buildSkTheme(colorScheme: / seedColor:)` | ボタン・入力欄・カード・ダイアログ・シート・スナックバー等の形と余白をそろえた ThemeData |
| `SkColorSchemes.monochrome(brightness)` | iOS グレー基調のモノクロ配色（黒／白がプライマリ） |
| `SkColorSchemes.seeded(seed, primary:)` | シード色から作る配色。プライマリだけ固定も可 |

### 部品

| 名前 | 内容 |
| --- | --- |
| `SkChoiceChip` | 選択時はプライマリで塗りつぶすだけ（チェックマークなし・枠線の太さも変えない） |
| `SkSegmentedControl` | 横幅いっぱいの単一選択の切り替え。選択中をプライマリで塗る |
| `SkSectionHeader` | 画面内のまとまりの見出し。右端に trailing |
| `SkPanel` | 影なし・細い枠線の平らなカード。onTap 可 |
| `SkEmptyState` | アイコン・タイトル・説明・ボタンの空状態 |
| `SkPill` | 状態や件数を示す小さなラベル |
| `SkSettingsSection` / `SkSettingsTile` / `SkSettingsSwitchTile` | 設定画面のグループと行。1 行ずつ枠を付ける並べ方（`separated`）と、行全体で切り替わるスイッチ行にも対応 |
| `SkMetricTile` | ラベル付きの数値（等幅数字） |
| `SkSheetHandle` / `showSkBottomSheet` | シートの取っ手と、共通設定のモーダルシート |
| `showSkConfirmDialog` | はい／いいえの確認ダイアログ（destructive 対応） |
| `SkSnackBar.show` | 積み上がらないスナックバー |
| `SkLoadingOverlay` | 画面を覆う処理中表示 |
| `SkStepper` | − と ＋ で値を増減。長押しで連続入力、値のタップにも対応 |
| `SkOptionTile` | 絞り込みや選択シートに並べる、丸いチェック付きの行 |
| `SkNumberKeyboardDone` | iOS の数字キーボードの上に「完了」を出す（`MaterialApp.builder` で包む） |
| `SkPremiumBadge` / `SkPremiumButton` | 有料機能のゴールドのバッジと購入ボタン |
| `SkPageIndicator` | オンボーディングなどの現在位置を示す点 |

文言は呼び出し側から渡します（パッケージ側では多言語化しません。`SkPremiumBadge` の既定値「PRO」だけは例外）。

公開名にはすべて `Sk` 接頭辞を付けています。アプリ側の `AppColors` や `AppTheme` などと
名前が衝突しないので、`show` / `hide` なしでそのまま import できます。

## 同じリポジトリのパッケージ

画面を含まない共通機能（レビュー依頼・計測・課金）は、別パッケージの
[sokuma_kit](packages/sokuma_kit/README.md) にあります。sokuma_ui だけを使うアプリには入りません。
OS から年齢層を受け取り、13 歳未満の人に機能を止める仕組みは、
[sokuma_age](packages/sokuma_age/README.md) にあります（Flutter 3.47 以上）。

## 導入方法（git 依存）

アプリの `pubspec.yaml` に追加します。

```yaml
dependencies:
  sokuma_ui:
    git:
      url: https://github.com/SOKu-ma/sokuma_ui.git
      ref: b847f478183f9fc1fab5ce0696fc71f815c7c656 # main のコミットで固定する（0.4.0）
```

```dart
import 'package:sokuma_ui/sokuma_ui.dart';

// モノクロ配色のアプリ
MaterialApp(
  theme: buildSkTheme(colorScheme: SkColorSchemes.monochrome(Brightness.light)),
  darkTheme: buildSkTheme(colorScheme: SkColorSchemes.monochrome(Brightness.dark)),
  home: ...,
);

// シード色で配色するアプリ
const seed = Color(0xFF00897B);
MaterialApp(
  theme: buildSkTheme(seedColor: seed),
  darkTheme: buildSkTheme(seedColor: seed, brightness: Brightness.dark),
  home: ...,
);

SkChoiceChip(
  label: 'FW',
  selected: position == 'FW',
  onSelected: (_) => setState(() => position = 'FW'),
);
```

バージョンを上げるときは `ref` を main の新しいコミットに変えて `flutter pub upgrade sokuma_ui` を実行します。

## ローカル開発（dependency_overrides）

sokuma_ui を手元で修正しながらアプリで確認したいときは、`dependency_overrides` で
ローカルのパスを参照させます。

1. sokuma_ui をアプリの隣などに clone する

   ```
   ~/dev/
   ├── sokuma_ui/
   └── my_app/
   ```

2. アプリ側に `pubspec_overrides.yaml` を作成する（`pubspec.yaml` は書き換えない）

   ```yaml
   # my_app/pubspec_overrides.yaml
   dependency_overrides:
     sokuma_ui:
       path: ../sokuma_ui
   ```

3. `flutter pub get` を実行する。以後 sokuma_ui の変更がホットリロードで反映されます。

4. 確認が終わったら sokuma_ui の変更を main にマージし、アプリ側は
   `pubspec_overrides.yaml` を削除して `pubspec.yaml` の `ref` をそのコミットに更新します。

`pubspec_overrides.yaml` はうっかりコミットしないよう、アプリ側の `.gitignore` に
追加しておくのがおすすめです。`pubspec.yaml` に直接 `dependency_overrides:` を
書いても同じように動きますが、その場合はコミット前に必ず消してください。

## example

部品とテーマの見た目は、ブラウザで確認できます（main への push ごとに自動更新）。

**https://www.so-kuma.com/sokuma_ui/**

ソースは `example/` にあります。手元で動かす場合は次のとおりです。

```sh
cd example
flutter run
```

## テスト

全テスト・Flutter の版違い・取り込みの確認は、PR の CI に任せます。変更は小さめの PR にして早めに push します。
手元では、書いている所の解析と、直した所のテストだけを流します。

## リリース手順

タグは付けません。アプリは main のコミットを `ref` で直接指定します。

1. `pubspec.yaml` の `version` と `CHANGELOG.md` を更新
2. `tool/check_public_safe.sh` を流し、鍵や手元のパスなど公開してはいけない文字列が
   入っていないかを確かめる
3. PR を作り、マージコミットで main に入れる（squash にすると、アプリが参照している
   コミットが main から外れる）

## License

MIT
