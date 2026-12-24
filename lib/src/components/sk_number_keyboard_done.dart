import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../tokens/sk_spacing.dart';

/// 数字キーボードの上に「完了」のバーを出す。
///
/// iOS の数字・電話番号キーボードには閉じるキーがないため、その入力欄に
/// フォーカスがあるあいだだけ、キーボードのすぐ上に出す。iOS 以外では出さない。
///
/// アプリ全体に 1 つだけ、`MaterialApp.builder` で包んで使う。
///
/// ```dart
/// MaterialApp(
///   builder: (context, child) =>
///       SkNumberKeyboardDone(label: '完了', child: child!),
/// )
/// ```
class SkNumberKeyboardDone extends StatefulWidget {
  const SkNumberKeyboardDone({
    super.key,
    required this.label,
    required this.child,
  });

  /// バーの高さ。
  static const double barHeight = 44;

  /// ボタンの文言（例: 「完了」）。
  final String label;
  final Widget child;

  @override
  State<SkNumberKeyboardDone> createState() => _SkNumberKeyboardDoneState();
}

class _SkNumberKeyboardDoneState extends State<SkNumberKeyboardDone> {
  bool _editingNumber = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_update);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_update);
    super.dispose();
  }

  void _update() {
    final type = FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<EditableText>()
        ?.keyboardType;
    // 小数・符号つきの指定も index は number と同じ。
    final value =
        type != null &&
        (type.index == TextInputType.number.index ||
            type.index == TextInputType.phone.index);
    if (mounted && value != _editingNumber) {
      setState(() => _editingNumber = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scheme = Theme.of(context).colorScheme;
    final keyboard = media.viewInsets.bottom;
    final shown =
        _editingNumber &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        keyboard > 0;

    // バーの有無でツリーの形を変えない（変えると画面の状態が失われる）。
    // 余白をバーの分だけ増やし、入力欄がバーに隠れないようにする。
    return Stack(
      children: [
        MediaQuery(
          data: shown
              ? media.copyWith(
                  viewInsets: media.viewInsets.copyWith(
                    bottom: keyboard + SkNumberKeyboardDone.barHeight,
                  ),
                )
              : media,
          child: widget.child,
        ),
        if (shown)
          Positioned(
            left: 0,
            right: 0,
            bottom: keyboard,
            height: SkNumberKeyboardDone.barHeight,
            // 入力欄の一部として扱い、onTapOutside を先に動かさない。
            child: TextFieldTapRegion(
              child: Material(
                color: scheme.surfaceContainerHigh,
                shape: Border(top: BorderSide(color: scheme.outlineVariant)),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: SkSpacing.sm,
                    ),
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.4,
                      child: TextButton(
                        onPressed: () =>
                            FocusManager.instance.primaryFocus?.unfocus(),
                        child: Text(widget.label),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
