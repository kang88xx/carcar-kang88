import 'package:carcar/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'selected choice labels render with readable contrast and retain typography',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Scaffold(
            body: Column(
              children: [
                ChoiceChip(
                  label: const Text('2시간'),
                  selected: true,
                  onSelected: (_) {},
                ),
                ChoiceChip(
                  label: const Text('4시간'),
                  selected: false,
                  onSelected: (_) {},
                ),
                const ChoiceChip(label: Text('사용 불가'), selected: false),
              ],
            ),
          ),
        ),
      );
      final selected = tester
          .renderObject<RenderParagraph>(find.text('2시간'))
          .text
          .style!;
      final unselected = tester
          .renderObject<RenderParagraph>(find.text('4시간'))
          .text
          .style!;
      final foreground = selected.color!.computeLuminance();
      final background = buildTheme().chipTheme.color!.resolve({
        WidgetState.selected,
      })!.computeLuminance();
      final ratio =
          (foreground > background ? foreground + .05 : background + .05) /
          (foreground > background ? background + .05 : foreground + .05);
      expect(ratio, greaterThanOrEqualTo(4.5));
      expect(selected.fontWeight, unselected.fontWeight);
      expect(selected.fontSize, unselected.fontSize);
      expect(unselected.color, isNot(Colors.white));
      final disabled = tester.widget<RawChip>(
        find.descendant(
          of: find.widgetWithText(ChoiceChip, '사용 불가'),
          matching: find.byType(RawChip),
        ),
      );
      expect(disabled.isEnabled, isFalse);
      expect(disabled.onSelected, isNull);
    },
  );

  test('every text and surface pair of the palette meets WCAG AA', () {
    double ratio(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return (x > y ? x + .05 : y + .05) / (x > y ? y + .05 : x + .05);
    }

    const surfaces = [
      Colors.white,
      Palette.canvas,
      Palette.soft,
      Palette.tint,
      Palette.highlight,
      Palette.info,
    ];
    for (final surface in surfaces) {
      expect(ratio(Palette.ink, surface), greaterThanOrEqualTo(7));
      expect(ratio(Palette.muted, surface), greaterThanOrEqualTo(4.5));
      expect(ratio(Palette.accentDeep, surface), greaterThanOrEqualTo(4.5));
    }
    // Buttons, the navy location sign and its yellow badge.
    expect(ratio(Colors.white, Palette.accent), greaterThanOrEqualTo(4.5));
    expect(ratio(Colors.white, Palette.ink), greaterThanOrEqualTo(7));
    expect(ratio(Palette.onInkMuted, Palette.ink), greaterThanOrEqualTo(7));
    expect(ratio(Palette.ink, Palette.signal), greaterThanOrEqualTo(7));
    expect(ratio(Palette.roseInk, Palette.rose), greaterThanOrEqualTo(4.5));
    expect(ratio(Colors.white, Palette.roseInk), greaterThanOrEqualTo(4.5));
    // Progress on the photo button while it reads.
    expect(
      ratio(Palette.accentDeep, Palette.highlight),
      greaterThanOrEqualTo(4.5),
    );
    // The outline of an off switch is a shape, not text.
    expect(ratio(Palette.switchOutline, Colors.white), greaterThanOrEqualTo(3));
  });
}
