import 'dart:async';

import 'package:flutter/material.dart';

import '../tokens/sk_radius.dart';
import '../tokens/sk_text_styles.dart';

/// − と ＋ で値を増減する部品。押し続けると連続で変わる。
///
/// 値の範囲や「未入力」の扱いはアプリごとに違うため、ここでは持たない。
/// 上限・下限では [onDecrement] / [onIncrement] に null を渡して無効にする。
class SkStepper extends StatelessWidget {
  const SkStepper({
    super.key,
    required this.valueText,
    required this.onDecrement,
    required this.onIncrement,
    required this.decrementTooltip,
    required this.incrementTooltip,
    this.onValueTap,
    this.valueWidth = 56,
    this.muted = false,
  });

  /// 表示する値（例: 「12」「なし」）。幅に収まらないときは縮める。
  final String valueText;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  /// 読み上げとホバーで使う説明（例: 「得点を減らす」）。
  final String decrementTooltip;
  final String incrementTooltip;

  /// 値を押したとき（直接入力を開くなど）。
  final VoidCallback? onValueTap;

  /// 値の表示幅。桁が変わっても − と ＋ の位置が動かないよう固定する。
  final double valueWidth;

  /// 未入力などで値を薄く出す。
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final value = SizedBox(
      width: valueWidth,
      height: 48,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            valueText,
            maxLines: 1,
            style: SkTextStyles.numeric.copyWith(
              fontSize: 20,
              color: muted ? scheme.onSurfaceVariant : scheme.onSurface,
            ),
          ),
        ),
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _RepeatingButton(
          icon: Icons.remove,
          tooltip: decrementTooltip,
          onPressed: onDecrement,
        ),
        if (onValueTap == null)
          value
        else
          Semantics(
            button: true,
            child: InkWell(
              onTap: onValueTap,
              borderRadius: SkRadius.smAll,
              child: value,
            ),
          ),
        _RepeatingButton(
          icon: Icons.add,
          tooltip: incrementTooltip,
          onPressed: onIncrement,
        ),
      ],
    );
  }
}

class _RepeatingButton extends StatefulWidget {
  const _RepeatingButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  State<_RepeatingButton> createState() => _RepeatingButtonState();
}

class _RepeatingButtonState extends State<_RepeatingButton> {
  static const _interval = Duration(milliseconds: 120);

  Timer? _timer;

  void _start() {
    _timer?.cancel();
    widget.onPressed?.call();
    _timer = Timer.periodic(_interval, (_) {
      final onPressed = widget.onPressed;
      if (onPressed == null) {
        _stop();
      } else {
        onPressed();
      }
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      excludeFromSemantics: true,
      onLongPressStart: widget.onPressed == null ? null : (_) => _start(),
      onLongPressEnd: (_) => _stop(),
      onLongPressCancel: _stop,
      // IconButton の tooltip は長押しに反応し、連続入力より先に勝つ。
      // 長押しでは出さない Tooltip で包み、読み上げとホバーだけに使う。
      child: Tooltip(
        message: widget.tooltip,
        triggerMode: TooltipTriggerMode.manual,
        child: IconButton.outlined(
          onPressed: widget.onPressed,
          icon: Icon(widget.icon, size: 20),
          color: scheme.onSurface,
          style: IconButton.styleFrom(
            side: BorderSide(
              color: widget.onPressed == null
                  ? scheme.outlineVariant
                  : scheme.outline,
            ),
          ),
        ),
      ),
    );
  }
}
