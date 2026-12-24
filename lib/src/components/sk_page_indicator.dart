import 'package:flutter/material.dart';

import '../tokens/sk_radius.dart';
import '../tokens/sk_spacing.dart';

/// 横に送る画面（オンボーディングなど）の現在位置を示す点。
///
/// 現在のページだけ横に伸ばす。
class SkPageIndicator extends StatelessWidget {
  const SkPageIndicator({
    super.key,
    required this.count,
    required this.current,
    this.activeColor,
    this.inactiveColor,
    this.semanticsLabel,
  });

  final int count;

  /// 0 から始まる現在のページ。
  final int current;

  /// 省略時は `colorScheme.primary`。
  final Color? activeColor;

  /// 省略時は `colorScheme.outline`。
  final Color? inactiveColor;

  /// 読み上げ用の説明（例: 「3 ページ中 1 ページ目」）。
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: semanticsLabel,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: SkSpacing.xs),
              width: i == current ? 24 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == current
                    ? activeColor ?? scheme.primary
                    : inactiveColor ?? scheme.outline,
                borderRadius: SkRadius.fullAll,
              ),
            ),
        ],
      ),
    );
  }
}
