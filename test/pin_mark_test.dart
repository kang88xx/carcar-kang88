import 'package:carcar/shared/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the default and saved pillar expose their location', (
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
    expect(find.bySemanticsLabel('주차 기둥'), findsOneWidget);
    expect(find.bySemanticsLabel('주차 기둥, 동문 옆 P-027'), findsOneWidget);
    final marks = tester
        .widgetList<ParkingPillar>(find.byType(ParkingPillar))
        .toList();
    expect(marks.map((m) => m.size), [36, 52]);
    expect(marks.map((m) => m.location), [null, '동문 옆 P-027']);
  });
}
