import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sokuma_ui/sokuma_ui.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
    theme: buildSkTheme(
      colorScheme: SkColorSchemes.monochrome(Brightness.light),
    ),
    home: Scaffold(body: Center(child: child)),
  );

  const rows = [SkSettingsTile(title: '規約'), SkSettingsTile(title: '版')];

  testWidgets('separated は 1 行ずつ別のパネルに分け、区切り線を出さない', (tester) async {
    await tester.pumpWidget(
      wrap(const SkSettingsSection(separated: true, children: rows)),
    );
    expect(find.byType(SkPanel), findsNWidgets(2));
    expect(find.byType(Divider), findsNothing);
    expect(
      tester.getTopLeft(find.byType(SkPanel).last).dy -
          tester.getBottomLeft(find.byType(SkPanel).first).dy,
      SkSpacing.sm,
    );
  });

  testWidgets('既定では 1 枚のパネルに区切り線で並べる', (tester) async {
    await tester.pumpWidget(wrap(const SkSettingsSection(children: rows)));
    expect(find.byType(SkPanel), findsOneWidget);
    expect(find.byType(Divider), findsOneWidget);
  });

  testWidgets('スイッチ行は文字を押しても切り替わる', (tester) async {
    var on = false;
    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) => SkSettingsSwitchTile(
            icon: Icons.insights,
            title: '通知',
            subtitle: '練習のリマインダー',
            value: on,
            onChanged: (value) => setState(() => on = value),
          ),
        ),
      ),
    );
    await tester.tap(find.text('通知'));
    await tester.pumpAndSettle();
    expect(on, isTrue);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(on, isFalse);
  });

  testWidgets('onChanged が null のスイッチ行は無効になる', (tester) async {
    await tester.pumpWidget(
      wrap(
        const SkSettingsSwitchTile(title: '通知', value: true, onChanged: null),
      ),
    );
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
  });
}
