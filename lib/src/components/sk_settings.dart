import 'package:flutter/material.dart';

import '../tokens/sk_radius.dart';
import '../tokens/sk_spacing.dart';
import 'sk_panel.dart';
import 'sk_section_header.dart';

/// 設定画面のグループ。見出しの下に、区切り線入りのパネルで行を並べる。
///
/// [separated] を true にすると、1 枚にまとめず 1 行ずつ別のパネルにする。
class SkSettingsSection extends StatelessWidget {
  const SkSettingsSection({
    super.key,
    this.title,
    required this.children,
    this.footer,
    this.separated = false,
  });

  final String? title;
  final List<Widget> children;

  /// パネルの下に出す補足説明。
  final String? footer;

  /// 1 行ずつ枠を付けて、間を空けて並べる。
  final bool separated;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null)
          SkSectionHeader(
            title: title!,
            padding: const EdgeInsets.only(
              left: SkSpacing.xs,
              bottom: SkSpacing.sm,
            ),
          ),
        if (separated)
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: SkSpacing.sm),
            SkPanel(
              padding: EdgeInsets.zero,
              borderRadius: SkRadius.mdAll,
              child: children[i],
            ),
          ]
        else
          SkPanel(
            padding: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: SkSpacing.lg),
                  children[i],
                ],
              ],
            ),
          ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              SkSpacing.xs,
              SkSpacing.sm,
              SkSpacing.xs,
              0,
            ),
            child: Text(footer!, style: theme.textTheme.bodySmall),
          ),
      ],
    );
  }
}

/// 設定画面の 1 行。
///
/// 右端は [trailing]（スイッチなど）か、[value] の文字列＋シェブロン。
class SkSettingsTile extends StatelessWidget {
  const SkSettingsTile({
    super.key,
    required this.title,
    this.icon,
    this.iconColor,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.showChevron,
    this.destructive = false,
  });

  final String title;
  final IconData? icon;

  /// アイコンの色。省略時は補助文字色。アイコンの下地はこの色を薄くしたもの。
  final Color? iconColor;
  final String? subtitle;

  /// 現在の設定値（例: 「ダーク」）。
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// 省略時は [onTap] があり [trailing] が無いときだけ表示する。
  final bool? showChevron;

  /// 削除など取り消せない操作の行。文字とアイコンをエラー色にする。
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = destructive
        ? scheme.error
        : iconColor ?? scheme.onSurfaceVariant;
    final chevron = showChevron ?? (onTap != null && trailing == null);

    return ListTile(
      onTap: onTap,
      leading: icon == null ? null : _SettingsIcon(icon: icon!, color: accent),
      title: Text(
        title,
        style: _titleStyle(theme, color: destructive ? scheme.error : null),
      ),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: _subtitleStyle(theme)),
      trailing:
          trailing ??
          (value == null && !chevron
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (value != null)
                      Text(
                        value!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    if (chevron)
                      Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                  ],
                )),
    );
  }
}

/// 設定画面のスイッチ行。スイッチだけでなく、行のどこを押しても切り替わる。
class SkSettingsSwitchTile extends StatelessWidget {
  const SkSettingsSwitchTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.icon,
    this.iconColor,
    this.subtitle,
  });

  final String title;
  final bool value;

  /// null の場合は無効状態になる。
  final ValueChanged<bool>? onChanged;
  final IconData? icon;

  /// アイコンの色。省略時は補助文字色。
  final Color? iconColor;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      secondary: icon == null
          ? null
          : _SettingsIcon(
              icon: icon!,
              color: iconColor ?? theme.colorScheme.onSurfaceVariant,
            ),
      title: Text(title, style: _titleStyle(theme)),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: _subtitleStyle(theme)),
    );
  }
}

TextStyle? _titleStyle(ThemeData theme, {Color? color}) => theme
    .textTheme
    .bodyMedium
    ?.copyWith(color: color, fontWeight: FontWeight.w600);

TextStyle? _subtitleStyle(ThemeData theme) => theme.textTheme.bodySmall
    ?.copyWith(color: theme.colorScheme.onSurfaceVariant);

/// 行の左に置く、薄い下地つきのアイコン。
class _SettingsIcon extends StatelessWidget {
  const _SettingsIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: SkRadius.smAll,
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }
}
