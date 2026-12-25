import 'dart:io';
import 'dart:ui' as ui;

import 'package:carcar/shared/components.dart';
import 'package:carcar/shared/roof_lettering.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the default and saved mark expose their location', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              Brand(),
              Brand(location: '동문 옆 P-027', large: true),
            ],
          ),
        ),
      ),
    );
    expect(find.text('주디'), findsNWidgets(2));
    expect(find.bySemanticsLabel('주차한 차'), findsOneWidget);
    expect(find.bySemanticsLabel('주차한 차, 동문 옆 P-027'), findsOneWidget);
    final marks = tester
        .widgetList<ParkingMark>(find.byType(ParkingMark))
        .toList();
    expect(marks.map((m) => m.size), [36, 52]);
    expect(marks.map((m) => m.location), [null, '동문 옆 P-027']);
  });

  testWidgets('the mark letters the floor on the roof, or nothing', (
    tester,
  ) async {
    Future<CustomPainter?> painterFor(String? location) async {
      await tester.pumpWidget(
        MaterialApp(home: ParkingMark(location: location)),
      );
      return tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(ParkingMark),
              matching: find.byType(CustomPaint),
            ),
          )
          .foregroundPainter;
    }

    expect(await painterFor(null), isNull);
    expect(await painterFor(''), isNull);

    // The real font, so different floors have different shapes.
    await tester.runAsync(() async {
      final bytes = await File(
        'assets/fonts/NotoSansKR-Bold.ttf',
      ).readAsBytes();
      await (FontLoader(
        'NotoSansKR',
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    });
    final inks = <String, Set<int>>{};
    for (final floor in roofLetteringStart.keys) {
      final painter = (await painterFor(floor))!;
      final recorder = ui.PictureRecorder();
      painter.paint(Canvas(recorder), const Size.square(1024));
      final picture = recorder.endRecording();
      final data = await tester.runAsync(() async {
        final image = await picture.toImage(1024, 1024);
        return image.toByteData();
      });
      final ink = {
        for (var i = 0; i < 1024 * 1024; i++)
          if (data!.getUint8(i * 4 + 3) > 127) i,
      };
      expect(ink, isNotEmpty, reason: floor);
      final xs = ink.map((i) => i % 1024).toList()..sort();
      final ys = ink.map((i) => i ~/ 1024).toList()..sort();
      // The roof between the windscreen and the rear window, from generate.cjs.
      expect(xs.first, greaterThan(512 - 235), reason: floor);
      expect(xs.last, lessThan(512 + 235), reason: floor);
      expect(ys.first, greaterThan(439), reason: floor);
      expect(ys.last, lessThan(790), reason: floor);
      expect((xs.first + xs.last) / 2, closeTo(511.5, 1), reason: floor);
      expect((ys.first + ys.last) / 2, closeTo(612, 4), reason: floor);
      inks[floor] = ink;
    }
    expect(inks, hasLength(11));
    expect(inks['B1'], isNot(equals(inks['B2'])));
    expect(inks['F1'], isNot(equals(inks['B1'])));
  });
}
