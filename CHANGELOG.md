# Changelog

## 0.4.0 - 2026-12-24

設定画面の部品を拡充。破壊的変更はなし。

### 追加

- `SkSettingsSection` の `separated`: 1 枚にまとめず、1 行ずつ枠を付けて並べる
- `SkSettingsSwitchTile`: 行のどこを押しても切り替わるスイッチ行

### 変更

- `SkSettingsTile` の説明文を補助文字色にした（これまでは本文と同じ色）

## 0.3.0 - 2026-12-24

複数のアプリに同じ実装があった部品を追加。破壊的変更はなし。

### 追加

- `SkStepper`: − と ＋ で値を増減。長押しで連続入力
- `SkOptionTile`: 絞り込みや選択シートに並べる選択行
- `SkNumberKeyboardDone`: iOS の数字キーボードの上に「完了」を出す
- `SkPremiumBadge` / `SkPremiumButton`: 有料機能のゴールドのバッジと購入ボタン
- `SkPageIndicator`: 横に送る画面の現在位置を示す点

## 0.2.0 - 2026-10-05

複数のアプリで重複していた配色・余白・部品を集約。

### 破壊的変更

- 公開名をすべて `Sk` 接頭辞に改名（アプリ側の `AppColors` / `AppSnackBar` /
  `buildAppTheme` などと衝突しないようにするため）。
  例: `AppColors` → `SkColors`、`AppChoiceChip` → `SkChoiceChip`、
  `buildAppTheme` → `buildSkTheme`、`showAppConfirmDialog` → `showSkConfirmDialog`
- `SkSpacing` の段を実使用に合わせて変更（12 / 20 を追加）。
  旧 `md 16 / lg 24 / xl 32` は新 `lg / xxl / xxxl` に読み替える
- `SkRadius` の段を変更。旧 `sm 4 / md 8` は新 `xs / sm` に読み替える
- `SkTextStyles.headline` / `title` を一段太く（w800 / w700）

### 追加

- トークン: `SkGrays`（iOS システムグレー）、`SkColors.premiumGold*`、
  `SkSpacing.xxs / xxl / xxxl`、`SkRadius.xs / xl / sheetTop`、
  `SkTextStyles.subtitle / numeric`
- テーマ: `SkColorSchemes.monochrome` / `seeded`、`buildSkTheme(colorScheme:, scaffoldBackgroundColor:)`。
  ボタン・入力欄・カード・ダイアログ・シート・スナックバー・ナビゲーションバー等の部品テーマ
- 部品: `SkSegmentedControl`、`SkSectionHeader`、`SkPanel`、`SkEmptyState`、
  `SkPill`、`SkSettingsSection` / `SkSettingsTile`、`SkMetricTile`、
  `SkSheetHandle` / `showSkBottomSheet`、`showSkConfirmDialog`、`SkSnackBar`、
  `SkLoadingOverlay`
- example を全部品のカタログに更新

### 修正

- `SkChoiceChip`: 無効状態で選択中のときにプライマリで塗らず、無効色で表示するよう修正
- `SkChoiceChip`: ライト / ダーク両テーマでの塗り・枠線をテストで担保
- example: ダークテーマと themeMode 切り替えを追加
- example を GitHub Pages で公開（https://www.so-kuma.com/sokuma_ui/）

## 0.1.0 - 2026-10-02

- 初回リリース
- トークン: `AppColors` / `AppSpacing` / `AppRadius` / `AppTextStyles`
- テーマ: `buildAppTheme(seedColor:)`
- 部品: `AppChoiceChip`（選択時はプライマリで塗りつぶし、チェックマークなし）
