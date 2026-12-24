import 'package:flutter/material.dart';

import '../tokens/sk_colors.dart';
import '../tokens/sk_radius.dart';
import '../tokens/sk_spacing.dart';
import '../tokens/sk_text_styles.dart';

/// 有料機能に付けるゴールドの小さなバッジ。
class SkPremiumBadge extends StatelessWidget {
  const SkPremiumBadge({super.key, this.label = 'PRO', this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: SkColors.premiumGoldGradient,
        borderRadius: SkRadius.xsAll,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 6,
          vertical: SkSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: SkColors.onPremiumGold),
              const SizedBox(width: SkSpacing.xxs),
            ],
            Text(
              label,
              style: const TextStyle(
                color: SkColors.onPremiumGold,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 購入画面や、有料機能への案内に使うゴールドのボタン。
class SkPremiumButton extends StatelessWidget {
  const SkPremiumButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.minHeight = 52,
  });

  final String label;

  /// null の場合は無効状態になる。
  final VoidCallback? onPressed;
  final IconData? icon;

  /// 購入の処理中。ラベルの代わりに進行表示を出し、押せなくする。
  final bool loading;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Opacity(
      opacity: enabled || loading ? 1 : 0.5,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: SkColors.premiumGoldGradient,
          borderRadius: SkRadius.mdAll,
        ),
        child: FilledButton(
          onPressed: enabled ? onPressed : null,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            foregroundColor: SkColors.onPremiumGold,
            disabledForegroundColor: SkColors.onPremiumGold,
            shadowColor: Colors.transparent,
            minimumSize: Size(64, minHeight),
            // 既定では上下に余白が付き、ゴールドの面だけがはみ出す。
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.symmetric(
              horizontal: SkSpacing.xl,
              vertical: SkSpacing.md,
            ),
            shape: const RoundedRectangleBorder(borderRadius: SkRadius.mdAll),
            textStyle: SkTextStyles.subtitle.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          child: loading
              ? SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: SkColors.onPremiumGold,
                    semanticsLabel: label,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 20),
                      const SizedBox(width: SkSpacing.sm),
                    ],
                    Flexible(child: Text(label, textAlign: TextAlign.center)),
                  ],
                ),
        ),
      ),
    );
  }
}
