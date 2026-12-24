import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sokuma_ui/sokuma_ui.dart';

void main() {
  Widget wrap(Widget child, {Brightness brightness = Brightness.light}) =>
      MaterialApp(
        theme: buildSkTheme(colorScheme: SkColorSchemes.monochrome(brightness)),
        home: Scaffold(body: Center(child: child)),
      );

  group('SkNumberKeyboardDone', () {
    Future<void> pump(WidgetTester tester, TextInputType type) async {
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) =>
              SkNumberKeyboardDone(label: '完了', child: child!),
          home: Scaffold(body: TextField(keyboardType: type)),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
    }

    const ios = TargetPlatformVariant({TargetPlatform.iOS});

    testWidgets('数字の入力中だけキーボードの上に出し、押すと閉じる', (tester) async {
      await pump(tester, const TextInputType.numberWithOptions(decimal: true));
      expect(find.text('完了'), findsOneWidget);
      final bar = tester.getRect(
        find.ancestor(
          of: find.text('完了'),
          matching: find.byType(TextFieldTapRegion),
        ),
      );
      expect(bar.bottom, tester.view.physicalSize.height - 300);
      expect(bar.height, SkNumberKeyboardDone.barHeight);
      expect(
        MediaQuery.of(tester.element(find.byType(Scaffold))).viewInsets.bottom,
        300 + SkNumberKeyboardDone.barHeight,
      );

      await tester.tap(find.text('完了'));
      await tester.pumpAndSettle();
      expect(find.text('完了'), findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
    }, variant: ios);

    testWidgets('文字の入力では出さない', (tester) async {
      await pump(tester, TextInputType.text);
      expect(find.text('完了'), findsNothing);
    }, variant: ios);

    testWidgets('Android では出さない', (tester) async {
      await pump(tester, TextInputType.number);
      expect(find.text('完了'), findsNothing);
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));
  });

  group('SkStepper', () {
    Widget stepper({
      required int value,
      required ValueChanged<int> onChanged,
      int max = 5,
      VoidCallback? onValueTap,
    }) => SkStepper(
      valueText: '$value',
      decrementTooltip: '減らす',
      incrementTooltip: '増やす',
      onDecrement: value > 0 ? () => onChanged(value - 1) : null,
      onIncrement: value < max ? () => onChanged(value + 1) : null,
      onValueTap: onValueTap,
    );

    testWidgets('増減し、下限では押せない', (tester) async {
      var value = 0;
      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (_, setState) => stepper(
              value: value,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.remove));
      await tester.pump();
      expect(value, 0);
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
      expect(value, 1);
      await tester.tap(find.byIcon(Icons.remove));
      await tester.pump();
      expect(value, 0);
    });

    testWidgets('押し続けると連続で増え、上限と指を離したときに止まる', (tester) async {
      var value = 0;
      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (_, setState) => stepper(
              value: value,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.add)),
      );
      await tester.pump(const Duration(milliseconds: 550));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(value, 5);
      await gesture.up();
      await tester.pump();

      final down = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.remove)),
      );
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump(const Duration(milliseconds: 120));
      await down.up();
      await tester.pump();
      final stopped = value;
      expect(stopped, inInclusiveRange(1, 4));
      await tester.pump(const Duration(seconds: 1));
      expect(value, stopped);
    });

    testWidgets('値を押せる', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        wrap(stepper(value: 3, onChanged: (_) {}, onValueTap: () => tapped++)),
      );
      await tester.tap(find.text('3'));
      expect(tapped, 1);
    });
  });

  group('SkOptionTile', () {
    testWidgets('選択中だけチェックを出し、選択状態を読み上げる', (tester) async {
      var tapped = 0;
      Widget tile(bool selected) => wrap(
        SkOptionTile(
          label: '公式戦',
          trailingText: '12',
          selected: selected,
          onTap: () => tapped++,
        ),
      );
      await tester.pumpWidget(tile(false));
      expect(find.byIcon(Icons.check), findsNothing);
      await tester.tap(find.text('公式戦'));
      expect(tapped, 1);

      await tester.pumpWidget(tile(true));
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(SkOptionTile)),
        isSemantics(isSelected: true, isButton: true, hasTapAction: true),
      );
    });
  });

  group('SkPremiumButton', () {
    testWidgets('押せる。処理中と null では押せない', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        wrap(SkPremiumButton(label: '購入する', onPressed: () => tapped++)),
      );
      await tester.tap(find.text('購入する'));
      expect(tapped, 1);

      await tester.pumpWidget(
        wrap(
          SkPremiumButton(
            label: '購入する',
            loading: true,
            onPressed: () => tapped++,
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(SkPremiumButton));
      expect(tapped, 1);

      await tester.pumpWidget(
        wrap(const SkPremiumButton(label: '購入する', onPressed: null)),
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    });
  });

  testWidgets('SkPageIndicator は現在のページだけ伸ばす', (tester) async {
    await tester.pumpWidget(wrap(const SkPageIndicator(count: 3, current: 1)));
    final dots = find.byType(AnimatedContainer);
    expect(dots, findsNWidgets(3));
    double width(int i) =>
        tester.widget<AnimatedContainer>(dots.at(i)).constraints!.maxWidth;
    expect([width(0), width(1), width(2)], [8, 24, 8]);
  });

  for (final brightness in Brightness.values) {
    testWidgets('狭い幅・大きな文字でもあふれない（${brightness.name}）', (tester) async {
      await tester.pumpWidget(
        wrap(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: 280,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SkStepper(
                    valueText: 'Nenhum',
                    decrementTooltip: '-',
                    incrementTooltip: '+',
                    onDecrement: null,
                    onIncrement: () {},
                  ),
                  SkOptionTile(
                    label: 'とても長い選択肢の名前がここに入ります',
                    subtitle: '補足の説明',
                    trailingText: '128',
                    selected: true,
                    onTap: () {},
                  ),
                  SkPremiumButton(
                    label: 'プレミアムプランを 7 日間無料で試す',
                    icon: Icons.workspace_premium,
                    onPressed: () {},
                  ),
                  const SkPremiumBadge(icon: Icons.lock),
                ],
              ),
            ),
          ),
          brightness: brightness,
        ),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
