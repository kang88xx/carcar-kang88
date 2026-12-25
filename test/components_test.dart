import 'package:carcar/app/theme.dart';
import 'package:carcar/shared/components.dart';
import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = FontLoader('NotoSansKR')
      ..addFont(rootBundle.load('assets/fonts/NotoSansKR-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/NotoSansKR-Bold.ttf'));
    await font.load();
  });

  test('words are joined inside and open at spaces and line breaks', () {
    const j = '\u2060';
    expect(keepWords('할 수 있어요.'), '할 수 있$j어$j요$j.');
    expect(keepWords('B2 C24'), 'B2 C24');
    expect(keepWords('P-27번'), 'P$j-${j}27$j번');
    expect(keepWords('가\n나'), '가\n나');
    expect(keepWords(''), '');
    expect(keepWords('가$j나'), '가$j나');
    final once = keepWords('P-27번 옆이에요.');
    expect(keepWords(once), once);
  });

  testWidgets('a sentence breaks between words and is read as written', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    const text = 'Android·iPhone 앱에서 설정할 수 있어요.';
    const long = '가나다라마바사아자차카타파하가나다라마바사아자차카타파하';
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: const Scaffold(
          body: SizedBox(
            width: 140,
            child: Column(children: [KeepAllText(text), KeepAllText(long)]),
          ),
        ),
      ),
    );
    expect(find.text(text), findsOneWidget);
    expect(find.bySemanticsLabel(text), findsOneWidget);
    RenderParagraph paragraph(String text) => tester.renderObject(
      find.text(keepWords(text), findRichText: true).last,
    );
    final joined = keepWords(text);
    final tops = <double>{};
    var start = 0;
    for (final word in joined.split(' ')) {
      final boxes = paragraph(text).getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + word.length),
      );
      expect(boxes.map((box) => box.top).toSet(), hasLength(1), reason: word);
      tops.add(boxes.first.top);
      start += word.length + 1;
    }
    expect(tops.length, greaterThan(1));
    // A word longer than the line still breaks and stays inside.
    expect(paragraph(long).size.width, lessThanOrEqualTo(140));
    expect(paragraph(long).size.height, greaterThan(40));
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('a destructive confirmation does not look like the main action', (
    tester,
  ) async {
    for (final destructive in [true, false]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => confirmAction(
                  context,
                  title: '삭제할까요?',
                  message: '되돌릴 수 없어요.',
                  action: '삭제',
                  destructive: destructive,
                ),
                child: const Text('열기'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      final material = tester.widget<Material>(
        find
            .descendant(
              of: find.widgetWithText(FilledButton, '삭제'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.color, destructive ? Palette.roseInk : Palette.accent);
      expect(material.textStyle!.color, Colors.white);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a switch that cannot be used keeps a readable title', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme().copyWith(platform: TargetPlatform.iOS),
        home: const Scaffold(
          body: SwitchRow(title: '가족 주차 알림', value: false, onChanged: null),
        ),
      ),
    );
    final title = tester.widget<Text>(find.text('가족 주차 알림'));
    expect(title.style!.color, Palette.muted);
    // The adaptive switch draws itself the iOS way inside the same widget and
    // leaves out the theme's colours and the outline of an off switch.
    expect(find.byType(CupertinoSwitch), findsNothing);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme().copyWith(platform: TargetPlatform.iOS),
        home: Scaffold(
          body: SwitchRow(title: '알림', value: false, onChanged: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byType(Switch),
      paints
        ..rrect(color: Palette.soft)
        ..rrect(color: Palette.switchOutline, style: PaintingStyle.stroke),
    );
  });
}
