import 'dart:async';
import 'dart:convert';

import 'package:carcar/app/theme.dart';
import 'package:carcar/core/app_controller.dart';
import 'package:carcar/core/models.dart';
import 'package:carcar/core/repository.dart';
import 'package:carcar/core/widget_links.dart';
import 'package:carcar/features/shell.dart';
import 'package:carcar/shared/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loading waits while [hold] is set, like a slow connection.
class HeldRepository extends DemoParkingRepository {
  HeldRepository(super.preferences);
  Completer<void>? hold;
  Object? failure;
  @override
  Future<List<Vehicle>> vehicles() async {
    await hold?.future;
    if (failure != null) throw failure!;
    return super.vehicles();
  }
}

/// A signed-in account that has no vehicle yet.
class NoVehicleRepository implements ParkingRepository {
  @override
  bool get isDemo => false;
  @override
  String get userId => 'me';
  @override
  Future<List<Vehicle>> vehicles() async => const [];
  @override
  void watch(void Function() onChange) {}
  @override
  Future<void> dispose() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const longFloor = '지하동쪽연결주차장가족전용층';
  const longZone = '엘리베이터연결통로옆주차구역';
  const longSpot = '12345678901234567890';
  const profileName = '함께차를이용하는가족구성원이름';
  const note = '엘리베이터 연결 통로 옆에 주차했어요.';
  final recordedAt = DateTime(2026, 11, 4, 12, 30);

  setUpAll(() async {
    final font = FontLoader('NotoSansKR')
      ..addFont(rootBundle.load('assets/fonts/NotoSansKR-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/NotoSansKR-Bold.ttf'));
    await font.load();
  });

  Future<HeldRepository> showHome(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    bool longValues = false,
    List<ParkingRecord>? records,
    List<FamilyMember>? members,
    double bottomInset = 0,
    double topInset = 0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    tester.view.padding = FakeViewPadding(top: topInset, bottom: bottomInset);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.resetPadding);
    const channel = MethodChannel('carcar/native');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final stored = <String, Object>{};
    if (longValues) {
      const vehicle = Vehicle(
        id: 'demo-car',
        ownerId: 'demo-me',
        name: '우리 가족이 함께 사용하는 차',
        plate: '123가 4567',
        apartment: '우리 가족 아파트 동쪽 주차장',
        floors: [longFloor],
        zones: [longZone],
        latestId: 'layout-record',
      );
      // Apartment settings allow 1–20 characters per configured floor/zone;
      // parking numbers allow 20 and profile names allow 40 characters.
      expect(longFloor.runes.length, lessThanOrEqualTo(20));
      expect(longZone.runes.length, lessThanOrEqualTo(20));
      expect(validatedProfileName(profileName), profileName);
      expect(
        const ParkingDraft(
          floor: longFloor,
          zone: longZone,
          spot: longSpot,
          note: note,
        ).validate(),
        isNull,
      );
      final record = ParkingRecord(
        id: 'layout-record',
        vehicleId: vehicle.id,
        floor: longFloor,
        zone: longZone,
        spot: longSpot,
        note: note,
        createdBy: 'demo-me',
        createdAt: recordedAt,
      );
      stored[DemoParkingRepository.storageKey] = jsonEncode({
        'profileName': profileName,
        'vehicles': [vehicle.toJson()],
        'records': [record.toJson()],
      });
    }
    if (records != null) {
      final vehicle = Vehicle(
        id: 'demo-car',
        ownerId: 'demo-me',
        name: '우리 가족 차',
        plate: '123가 4567',
        apartment: '우리집 아파트',
        latestId: records.firstOrNull?.id,
      );
      stored[DemoParkingRepository.storageKey] = jsonEncode({
        'vehicles': [vehicle.toJson()],
        'records': [for (final record in records) record.toJson()],
      });
    }
    SharedPreferences.setMockInitialValues(stored);
    final preferences = await SharedPreferences.getInstance();
    final repository = HeldRepository(preferences);
    await repository.initialize();
    final controller = AppController(repository);
    await controller.initialize();
    if (members != null) controller.members = members;
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme().copyWith(platform: TargetPlatform.iOS),
        home: AppShell(
          controller: controller,
          preferences: preferences,
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  ParkingRecord parked({
    String authorId = 'demo-me',
    String zone = 'C',
    String spot = '',
    DateTime? createdAt,
  }) => ParkingRecord(
    id: 'layout-record',
    vehicleId: 'demo-car',
    floor: 'B2',
    zone: zone,
    spot: spot,
    note: '',
    createdBy: authorId,
    createdAt: createdAt ?? recordedAt,
  );
  ParkingRecord written(String id, String label, {int hoursAgo = 1}) =>
      ParkingRecord(
        id: id,
        vehicleId: 'demo-car',
        locationLabel: label,
        spot: '',
        note: '',
        createdBy: 'demo-me',
        createdAt: recordedAt.subtract(Duration(hours: hoursAgo)),
      );

  double lettering(WidgetTester tester, String text) => tester
      .renderObject<RenderParagraph>(find.text(text))
      .text
      .style!
      .fontSize!;

  testWidgets('a short location is lettered large and a long one stays whole', (
    tester,
  ) async {
    await showHome(
      tester,
      size: const Size(393, 852),
      records: [written('short', 'B2 C24')],
    );
    expect(lettering(tester, 'B2 C24'), 60);
    expect(tester.takeException(), isNull);

    final long = '롯데백화점 본점 지하 3층 에스컬레이터 옆 기둥 37번 ' * 2;
    final label = long.trim();
    expect(label.runes.length, lessThanOrEqualTo(maxLocationLabelLength));
    await showHome(
      tester,
      size: const Size(320, 740),
      textScale: 1.3,
      records: [written('long', label)],
    );
    // No line limit and no ellipsis: the smallest size shows every word.
    final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
    expect(paragraph.text.style!.fontSize, 28);
    expect(paragraph.maxLines, isNull);
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home is titled with the car and its pillar shows a sure floor', (
    tester,
  ) async {
    await showHome(
      tester,
      size: const Size(393, 852),
      records: [written('floor', 'B2 C24')],
    );
    final header = find.byKey(const ValueKey('app-shell-header'));
    expect(
      find.descendant(of: header, matching: find.text('우리 가족 차')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: header, matching: find.textContaining('123가 4567')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('주차한 차, B2'), findsOneWidget);

    // A place without a floor keeps the plain car instead of unreadable words.
    await showHome(
      tester,
      size: const Size(393, 852),
      records: [written('gate', '정문 옆 방문객 주차장')],
    );
    expect(find.bySemanticsLabel('주차한 차'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('주차한 차, ')), findsNothing);
  });

  testWidgets('places written before are one tap away in the record sheet', (
    tester,
  ) async {
    await showHome(
      tester,
      size: const Size(393, 852),
      records: [
        written('a', 'B2 C24'),
        written('b', '103동 P-27', hoursAgo: 20),
        written('c', 'B2 C24', hoursAgo: 40),
        parked(),
      ],
    );
    await tester.tap(find.text('주차 기록하기'));
    await tester.pumpAndSettle();
    expect(find.text('최근에 주차한 곳'), findsOneWidget);
    // Each place once, newest first, however it was written.
    expect(find.widgetWithText(ChoiceChip, 'B2 C24'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, '103동 P-27'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'B2 C구역'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNWidgets(3));
    expect(
      tester.getTopLeft(find.widgetWithText(ChoiceChip, 'B2 C24')).dx,
      lessThan(
        tester.getTopLeft(find.widgetWithText(ChoiceChip, '103동 P-27')).dx,
      ),
    );
    String field() => tester
        .widget<TextField>(find.widgetWithText(TextField, '주차 위치'))
        .controller!
        .text;

    await tester.tap(find.widgetWithText(ChoiceChip, '103동 P-27'));
    await tester.pumpAndSettle();
    expect(field(), '103동 P-27');
    // The same chip takes its place back out.
    await tester.tap(find.widgetWithText(ChoiceChip, '103동 P-27'));
    await tester.pumpAndSettle();
    expect(field(), isEmpty);
    // Chip taps alone are not a draft worth a confirmation.
    await tester.tap(find.byTooltip('기록 창 닫기'));
    await tester.pumpAndSettle();
    expect(find.text('기록을 그만둘까요?'), findsNothing);
    expect(find.byType(Dialog), findsNothing);

    await tester.tap(find.text('주차 기록하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '103동 P-27'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('체험 기록 저장'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(find.bySemanticsLabel('마지막 주차 위치 103동 P-27'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a history place never replaces typed words and yields to a photo',
    (tester) async {
      await showHome(
        tester,
        size: const Size(393, 852),
        records: [written('a', 'B2 C24')],
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const picker = MethodChannel('plugins.flutter.io/image_picker');
      const native = MethodChannel('carcar/native');
      messenger.setMockMethodCallHandler(
        picker,
        (_) async => '/local/sign.jpg',
      );
      messenger.setMockMethodCallHandler(
        native,
        (call) async => call.method == 'recognizeText'
            ? [
                for (final (index, line) in ['B3', 'A12'].indexed)
                  {
                    'text': line,
                    'left': .3,
                    'top': .4 + index * .12,
                    'width': .4,
                    'height': .1,
                  },
              ]
            : null,
      );
      addTearDown(() {
        messenger.setMockMethodCallHandler(picker, null);
        messenger.setMockMethodCallHandler(native, null);
      });
      await tester.tap(find.text('주차 기록하기'));
      await tester.pumpAndSettle();
      final field = find.widgetWithText(TextField, '주차 위치');
      String value() => tester.widget<TextField>(field).controller!.text;

      await tester.enterText(field, '동문 옆');
      await tester.pumpAndSettle();
      expect(find.text('최근에 주차한 곳'), findsNothing);
      // Emptied again, the form offers history and has nothing to confirm.
      await tester.tap(find.byTooltip('위치 지우기'));
      await tester.pumpAndSettle();
      expect(find.text('최근에 주차한 곳'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'B2 C24'));
      await tester.pumpAndSettle();
      expect(value(), 'B2 C24');
      // The car is somewhere else today: the photo is the location, alone.
      await tester.tap(find.text('표지판 촬영'));
      await tester.pumpAndSettle();
      expect(value(), 'B3 A12');
      expect(find.text('최근에 주차한 곳'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('history finds a record by the words it shows', (tester) async {
    await showHome(
      tester,
      size: const Size(393, 852),
      records: [parked(spot: '24')],
    );
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('주차 이력'),
      ),
    );
    await tester.pumpAndSettle();
    for (final query in ['C구역', ' 24번 ', 'b2']) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pumpAndSettle();
      expect(find.text('C구역 · 24번'), findsOneWidget, reason: query);
    }
    await tester.enterText(find.byType(TextField), 'D구역');
    await tester.pumpAndSettle();
    expect(find.text('검색한 기록이 없어요'), findsOneWidget);
  });

  /// Without an answer from the native side the first load and the camera
  /// never return.
  void quietNative() {
    const native = MethodChannel('carcar/native');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const picker = MethodChannel('plugins.flutter.io/image_picker');
    messenger.setMockMethodCallHandler(native, (_) async => null);
    messenger.setMockMethodCallHandler(picker, (_) async => null);
    addTearDown(() {
      messenger.setMockMethodCallHandler(native, null);
      messenger.setMockMethodCallHandler(picker, null);
    });
  }

  testWidgets('a widget tap opens the sheet while a refresh is still running', (
    tester,
  ) async {
    quietNative();
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final repository = HeldRepository(preferences);
    await repository.initialize();
    final controller = AppController(repository);
    await controller.initialize();
    addTearDown(controller.dispose);
    repository.hold = Completer<void>();
    unawaited(controller.refresh());
    expect(controller.loading, isTrue);
    final handled = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: AppShell(
          controller: controller,
          preferences: preferences,
          onLogout: () async {},
          widgetDestination: WidgetDestination.parking,
          widgetLinkId: 7,
          onWidgetLinkHandled: handled.add,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(handled, [7]);
    expect(find.text('어디에 주차했나요?'), findsOneWidget);
    repository.hold!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('a widget tap with no car is dropped instead of firing later', (
    tester,
  ) async {
    quietNative();
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final controller = AppController(NoVehicleRepository());
    await controller.initialize();
    addTearDown(controller.dispose);
    final handled = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: AppShell(
          controller: controller,
          preferences: preferences,
          onLogout: () async {},
          widgetDestination: WidgetDestination.parking,
          widgetLinkId: 3,
          onWidgetLinkHandled: handled.add,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(handled, [3]);
    expect(find.text('어디에 주차했나요?'), findsNothing);
  });

  testWidgets('an invitation opened during the demo leads to signing in', (
    tester,
  ) async {
    quietNative();
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final repository = DemoParkingRepository(preferences);
    await repository.initialize();
    final controller = AppController(repository);
    await controller.initialize();
    addTearDown(controller.dispose);
    var loggedOut = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: AppShell(
          controller: controller,
          preferences: preferences,
          onLogout: () async => loggedOut++,
          pendingInvite: 'ABCD',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('체험을 끝내고 로그인하면'), findsOneWidget);
    expect(find.textContaining('이미 연결된 차량이 있어요'), findsNothing);
    await tester.tap(find.text('체험 끝내고 로그인하기'));
    await tester.pumpAndSettle();
    expect(loggedOut, 1);
  });

  testWidgets('the camera beside the record action opens the sheet shooting', (
    tester,
  ) async {
    final picked = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const picker = MethodChannel('plugins.flutter.io/image_picker');
    messenger.setMockMethodCallHandler(picker, (call) async {
      picked.add(call.method);
      // The family member backs out of the camera.
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(picker, null));
    await showHome(
      tester,
      size: const Size(393, 852),
      records: [written('a', 'B2 C24')],
    );
    final camera = find.byTooltip('표지판 바로 촬영');
    expect(camera.hitTestable(), findsOneWidget);
    expect(tester.getSize(camera).shortestSide, greaterThanOrEqualTo(48));
    // One row with the labelled action, which stays the wider of the two.
    expect(
      tester.getCenter(camera).dy,
      closeTo(tester.getCenter(find.text('주차 기록하기')).dy, 1),
    );
    await tester.tap(camera);
    await tester.pumpAndSettle();
    expect(find.text('어디에 주차했나요?'), findsOneWidget);
    expect(picked, ['pickImage']);
    // Backing out leaves a form that still takes a typed location.
    expect(find.widgetWithText(TextField, '주차 위치'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a freeform location is readable and searchable verbatim', (
    tester,
  ) async {
    const label = '103동 P-27 정문 옆';
    await showHome(
      tester,
      records: [
        ParkingRecord(
          id: 'label',
          vehicleId: 'demo-car',
          floor: '',
          zone: '',
          locationLabel: label,
          spot: '',
          note: '',
          createdBy: 'demo-me',
          createdAt: recordedAt,
        ),
      ],
    );
    expect(find.text(label), findsOneWidget);
    expect(find.text('구역'), findsNothing);
    await tester.tap(find.text('주차 이력'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'p-27');
    await tester.pumpAndSettle();
    expect(find.text(label), findsOneWidget);
    expect(find.text('구역'), findsNothing);
  });

  testWidgets('family member named 나 is credited as the author', (
    tester,
  ) async {
    await showHome(
      tester,
      records: [parked(authorId: 'demo-family')],
      members: const [FamilyMember(id: 'demo-family', name: '나', owner: false)],
    );
    expect(find.text('나님 기록'), findsOneWidget);
    expect(find.text('내 기록'), findsNothing);
  });

  final header = find.byKey(const ValueKey('app-shell-header'));
  final body = find.byKey(const ValueKey('app-shell-scroll'));

  testWidgets('home record action opens without scrolling on a normal phone', (
    tester,
  ) async {
    await showHome(tester);
    final record = find.text('주차 기록하기');
    expect(record.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(record);
    await tester.pumpAndSettle();
    expect(find.text('어디에 주차했나요?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('record action stays on one line with large text at 320px', (
    tester,
  ) async {
    await showHome(
      tester,
      size: const Size(320, 740),
      textScale: 1.3,
      topInset: 59,
      bottomInset: 34,
    );
    const label = '주차 기록하기';
    final record = find.text(label);
    await tester.ensureVisible(record);
    await tester.pumpAndSettle();
    final paragraph = tester.renderObject<RenderParagraph>(record);
    expect(
      paragraph.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: label.length),
      ),
      hasLength(1),
    );
    expect(record.hitTestable(), findsOneWidget);
    await tester.tap(record);
    await tester.pumpAndSettle();
    expect(find.text('어디에 주차했나요?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'iOS navigation counts its 34px inset once at $width / ${scale}x',
        (tester) async {
          await showHome(
            tester,
            size: Size(width, 844),
            textScale: scale,
            bottomInset: 34,
          );
          final bar = find.byType(NavigationBar);
          final rect = tester.getRect(bar);
          expect(rect.height, 72);
          expect(rect.bottom, 844 - 34 - 8);
          final centers = [
            for (final label in ['주차 위치', '주차 이력', '우리 가족', '설정'])
              tester.getCenter(
                find.descendant(of: bar, matching: find.text(label)),
              ),
          ];
          for (var i = 1; i < centers.length; i++) {
            expect(centers[i].dy, centers.first.dy);
            expect(
              centers[i].dx - centers[i - 1].dx,
              closeTo((width - 24) / 4, 0.01),
            );
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final size in [const Size(320, 740), const Size(393, 852)]) {
    testWidgets(
      'iOS ${size.width}px navigation leaves readable gaps across all tabs at 1.3x',
      (tester) async {
        await showHome(tester, size: size, textScale: 1.3, bottomInset: 34);
        const labels = ['주차 위치', '주차 이력', '우리 가족', '설정'];
        final bar = find.byType(NavigationBar);
        for (var selected = 0; selected < labels.length; selected++) {
          await tester.tap(
            find.descendant(of: bar, matching: find.text(labels[selected])),
          );
          await tester.pumpAndSettle();
          expect(tester.widget<NavigationBar>(bar).selectedIndex, selected);
          final bounds = tester.getRect(bar);
          expect(bounds.bottom, size.height - 34 - 8);
          final slotWidth = bounds.width / labels.length;
          Rect? previous;
          for (var index = 0; index < labels.length; index++) {
            final label = labels[index];
            final finder = find.descendant(of: bar, matching: find.text(label));
            final paragraph = tester.renderObject<RenderParagraph>(finder);
            final boxes = paragraph.getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: label.length),
            );
            expect(boxes, hasLength(1), reason: '$label must stay on one line');
            final painted = boxes.single.toRect().shift(
              paragraph.localToGlobal(Offset.zero),
            );
            expect(
              painted.left,
              greaterThanOrEqualTo(bounds.left + slotWidth * index + 6),
              reason: '$label needs space before its text',
            );
            expect(
              painted.right,
              lessThanOrEqualTo(bounds.left + slotWidth * (index + 1) - 6),
              reason: '$label needs space after its text',
            );
            expect(painted.bottom, lessThanOrEqualTo(bounds.bottom - 7));
            if (previous != null) {
              expect(painted.left - previous.right, greaterThanOrEqualTo(12));
            }
            previous = painted;
            expect(finder.hitTestable(), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        }
      },
    );
  }

  testWidgets('home keeps widget guidance and history stays in its own tab', (
    tester,
  ) async {
    await showHome(tester, bottomInset: 34);
    for (final removed in ['사진 기록', '차량 찾기', '이력 보기', '위젯', '최근 주차 기록']) {
      expect(find.text(removed), findsNothing);
    }
    expect(find.text('마지막 주차 위치'), findsOneWidget);
    await tester.ensureVisible(find.text('추가 방법 보기'));
    await tester.pumpAndSettle();
    expect(find.text('추가 방법 보기').hitTestable(), findsOneWidget);
    expect(find.text('위젯 설정'), findsNothing);
    expect(find.text('가족 공유를 둘러보세요'), findsOneWidget);
    await tester.tap(find.text('주차 이력'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.textContaining('200'), findsNothing);
    expect(find.text('C구역 · 24번'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('each page is titled with the name of its tab', (tester) async {
    await showHome(tester, bottomInset: 34);
    final bar = find.byType(NavigationBar);
    for (final label in ['주차 이력', '우리 가족', '설정']) {
      await tester.tap(find.descendant(of: bar, matching: find.text(label)));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: header, matching: find.text(label)),
        findsOneWidget,
      );
    }
    for (final slogan in [
      '쌓여 가는 주차 기록',
      '우리 가족, 같은 자리',
      '나에게 맞게 사용하기',
      '필요한 기능만 편안하게 설정하세요.',
    ]) {
      expect(find.text(slogan), findsNothing);
    }
    // The family page keeps the one line that says who can see the car.
    await tester.tap(find.descendant(of: bar, matching: find.text('우리 가족')));
    await tester.pumpAndSettle();
    expect(find.text('초대한 가족만 우리 차의 위치를 볼 수 있어요.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('widget guide only explains this phone and has no detour', (
    tester,
  ) async {
    await showHome(tester, bottomInset: 34);
    await tester.ensureVisible(find.text('추가 방법 보기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('추가 방법 보기'));
    await tester.pumpAndSettle();
    expect(find.text('홈 화면에 주차 위치 두기'), findsOneWidget);
    expect(find.text('iPhone·iPad'), findsOneWidget);
    expect(find.text('다른 가족의 새 기록은 앱을 열면 위젯에 보여요.'), findsOneWidget);
    for (final removed in ['Android', '위젯 설정으로 이동']) {
      expect(find.text(removed), findsNothing);
    }
    for (final removed in ['Android 위젯의', '별도의 위젯 저장 권한', '위젯 상단은']) {
      expect(find.textContaining(removed), findsNothing);
    }
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    expect(find.text('홈 화면에 주차 위치 두기'), findsNothing);
    // Closing stays on the home tab instead of jumping to settings.
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
    expect(find.text('마지막 주차 위치'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('refreshing spins inside its white button on every tab', (
    tester,
  ) async {
    final repository = await showHome(tester, records: [parked()]);
    final refresh = find.byTooltip('최신 위치 새로고침');
    final spinner = find.byType(CircularProgressIndicator);
    IconButton button() => tester.widget<IconButton>(
      find.ancestor(
        of: find.byWidgetPredicate(
          (w) =>
              w is CircularProgressIndicator ||
              (w is Icon && w.icon == Icons.refresh_rounded),
        ),
        matching: find.byType(IconButton),
      ),
    );
    expect(spinner, findsNothing);
    expect(button().onPressed, isNotNull);

    repository.hold = Completer<void>();
    await tester.tap(refresh);
    await tester.pump();
    // One indicator, on the button that was pressed; the card keeps its place.
    expect(spinner, findsOneWidget);
    expect(find.descendant(of: refresh, matching: spinner), findsOneWidget);
    expect(find.byIcon(Icons.refresh_rounded), findsNothing);
    expect(button().onPressed, isNull);
    expect(
      button().style!.backgroundColor!.resolve({WidgetState.disabled}),
      Colors.white,
    );
    expect(find.text('마지막 주차 위치'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('주차 이력'),
      ),
    );
    await tester.pump();
    expect(find.descendant(of: refresh, matching: spinner), findsOneWidget);

    repository.hold!.complete();
    await tester.pumpAndSettle();
    expect(spinner, findsNothing);
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
    expect(button().onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  for (final width in [360.0, 375.0, 393.0]) {
    testWidgets('a failed refresh reads on one line at ${width}px', (
      tester,
    ) async {
      final repository = await showHome(
        tester,
        size: Size(width, 800),
        records: [parked()],
      );
      repository.failure = StateError('offline');
      await tester.tap(find.byTooltip('최신 위치 새로고침'));
      await tester.pumpAndSettle();
      const message = '연결이 불안정해요. 다시 시도해 주세요.';
      final lines = tester
          .renderObject<RenderParagraph>(
            find.text(keepWords(message), findRichText: true).last,
          )
          .getBoxesForSelection(
            TextSelection(
              baseOffset: 0,
              extentOffset: keepWords(message).length,
            ),
          )
          .map((box) => box.top)
          .toSet();
      expect(lines, hasLength(1));
      expect(find.byTooltip('다시 시도'), findsOneWidget);
      expect(find.text('마지막 주차 위치'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (invited, text) in const [
    (false, '새로 등록하거나 받은 초대로 참여해요.'),
    (true, '가족 차의 주차 위치를 함께 봐요.'),
  ]) {
    for (final (size, scale) in const [
      (Size(320, 740), 1.0),
      (Size(393, 852), 1.3),
    ]) {
      testWidgets('first-run description stays on one line at '
          '${size.width}px / ${scale}x (invited: $invited)', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        const channel = MethodChannel('carcar/native');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (_) async => null);
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        SharedPreferences.setMockInitialValues({});
        final controller = AppController(NoVehicleRepository());
        await controller.initialize();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(),
            home: AppShell(
              controller: controller,
              preferences: await SharedPreferences.getInstance(),
              onLogout: () async {},
              pendingInvite: invited ? 'a' * 48 : null,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final lines = tester
            .renderObject<RenderParagraph>(
              find.text(keepWords(text), findRichText: true).last,
            )
            .getBoxesForSelection(
              TextSelection(
                baseOffset: 0,
                extentOffset: keepWords(text).length,
              ),
            )
            .map((box) => box.top)
            .toSet();
        expect(lines, hasLength(1));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('first home without a record does not advertise the widget', (
    tester,
  ) async {
    await showHome(tester, records: []);
    expect(find.text('아직 주차 기록이 없어요'), findsOneWidget);
    expect(find.text('추가 방법 보기'), findsNothing);
    expect(find.byTooltip('위젯 안내 닫기'), findsNothing);
    expect(find.text('주차 기록하기').hitTestable(), findsOneWidget);
    expect(find.text('가족 공유를 둘러보세요'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('location card draws nothing for a missing number', (
    tester,
  ) async {
    final createdAt = DateTime.now().subtract(const Duration(minutes: 1));
    await showHome(tester, records: [parked(createdAt: createdAt)]);
    expect(find.text('마지막 주차 위치'), findsOneWidget);
    expect(find.text('C구역'), findsOneWidget);
    expect(find.text('번호 미입력'), findsNothing);
    expect(find.textContaining(RegExp(r'^.+번$')), findsNothing);
    // The P mark stays in the tab bar only.
    expect(
      find.descendant(
        of: body,
        matching: find.byIcon(Icons.local_parking_rounded),
      ),
      findsNothing,
    );
    expect(find.text('내 기록'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is KeepAllText &&
            RegExp(r'^(오늘|어제) \d\d:\d\d$').hasMatch(w.data!),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('주차 이력'));
    await tester.pumpAndSettle();
    expect(find.text('C구역'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is KeepAllText &&
            RegExp(r'^나 · (오늘|어제) \d\d:\d\d$').hasMatch(w.data!),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('home and history do not repeat a unit the family typed', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await showHome(
        tester,
        records: [parked(zone: 'A구역', spot: '24번')],
      );
      expect(find.text('A구역'), findsOneWidget);
      expect(find.text('24번'), findsOneWidget);
      final floor = tester.getRect(
        find.descendant(of: body, matching: find.text('B2')).first,
      );
      final zone = tester.getRect(find.text('A구역'));
      final spot = tester.getRect(find.text('24번'));
      expect(floor.right, lessThan(zone.left));
      expect(zone.bottom, lessThanOrEqualTo(spot.top));
      expect(find.bySemanticsLabel('마지막 주차 위치 B2 · A구역 · 24번'), findsOneWidget);
      await tester.tap(find.text('주차 이력'));
      await tester.pumpAndSettle();
      expect(find.text('A구역 · 24번'), findsOneWidget);
      expect(find.textContaining('번번'), findsNothing);
      expect(find.textContaining('구역구역'), findsNothing);
      expect(find.textContaining('구역 구역'), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('the side menu holds its text at 1024x768 with 2x text', (
    tester,
  ) async {
    await showHome(tester, size: const Size(1024, 768), textScale: 2);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.widgetWithText(ListTile, '설정').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one tap clears the history search', (tester) async {
    await showHome(tester, bottomInset: 34);
    await tester.tap(find.text('주차 이력'));
    await tester.pumpAndSettle();
    final clear = find.byTooltip('검색어 지우기');
    expect(find.text('주차 위치 검색'), findsOneWidget);
    expect(clear, findsNothing);
    await tester.enterText(find.byType(TextField), '없는 곳');
    await tester.pumpAndSettle();
    expect(find.text('검색한 기록이 없어요'), findsOneWidget);
    expect(tester.getSize(clear).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(clear).height, greaterThanOrEqualTo(48));
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(clear, findsNothing);
    expect(find.text('C구역 · 24번'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('history search ignores how a place is spaced and named', (
    tester,
  ) async {
    ParkingRecord place(String id, String floor, String zone, String spot) =>
        ParkingRecord(
          id: id,
          vehicleId: 'demo-car',
          floor: floor,
          zone: zone,
          spot: spot,
          note: id == 'a' ? '엘리베이터 옆' : '',
          createdBy: 'demo-me',
          createdAt: recordedAt,
        );
    await showHome(
      tester,
      size: const Size(393, 1200),
      records: [
        place('a', 'B2', 'C', '24'),
        place('b', 'F3', 'E', '7'),
        written('c', '103동 P-27'),
      ],
    );
    await tester.tap(find.text('주차 이력'));
    await tester.pumpAndSettle();
    const a = 'C구역 · 24번', b = 'E구역 · 7번', c = '103동 P-27';
    for (final (query, row) in const [
      ('지하 2층', a),
      ('지하2층', a),
      ('B2 C구역', a),
      ('B2 · C구역 · 24번', a),
      ('C24', a),
      ('b2c24', a),
      ('B2-C24', a),
      ('엘리베이터옆', a),
      ('3층', b),
      ('지상 3층', b),
      ('F3 E7', b),
      ('103동p27', c),
      ('P 27', c),
    ]) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pumpAndSettle();
      for (final other in [a, b, c]) {
        expect(
          find.text(other),
          other == row ? findsOneWidget : findsNothing,
          reason: '$query / $other',
        );
      }
    }
    for (final query in ['C25', '지하 3층', 'B2 E', '-', ' · ']) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pumpAndSettle();
      expect(find.text('검색한 기록이 없어요'), findsOneWidget, reason: query);
    }
  });

  testWidgets('history search never joins or splits numbers', (tester) async {
    ParkingRecord place(String id, String floor, String zone, String spot) =>
        ParkingRecord(
          id: id,
          vehicleId: 'demo-car',
          floor: floor,
          zone: zone,
          spot: spot,
          note: '',
          createdBy: 'demo-me',
          createdAt: recordedAt,
        );
    await showHome(
      tester,
      size: const Size(393, 1200),
      records: [
        written('a', 'B2 4번'),
        place('b', 'B12', 'A1', '23'),
        written('c', '103동 1204'),
      ],
    );
    await tester.tap(find.text('주차 이력'));
    await tester.pumpAndSettle();
    const a = 'B2 4번', b = 'A1구역 · 23번', c = '103동 1204';
    for (final (query, rows) in const [
      ('24', <String>[]),
      ('2층', <String>[]),
      ('B24', <String>[]),
      ('123', <String>[]),
      ('03동', <String>[]),
      ('204', <String>[]),
      ('2 4', [a]),
      ('B2-4', [a]),
      ('12층', [b]),
      ('A1 23', [b]),
      ('23', [b]),
      ('1204', [c]),
      ('103동1204', [c]),
      ('  ', [a, b, c]),
    ]) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pumpAndSettle();
      for (final row in [a, b, c]) {
        expect(
          find.text(row),
          rows.contains(row) ? findsOneWidget : findsNothing,
          reason: '$query / $row',
        );
      }
    }
  });

  testWidgets('a place saved by floor is offered in both ways to write', (
    tester,
  ) async {
    await showHome(
      tester,
      size: const Size(393, 852),
      records: [
        written('a', 'B2 C24'),
        // The same place, picked by floor and zone.
        parked(spot: '24'),
        parked(zone: 'D', spot: '7'),
        parked(zone: 'D', spot: '7'),
      ],
    );
    await tester.tap(find.text('주차 기록하기'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'B2 C24'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'B2 D구역 7번'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNWidgets(2));
    await tester.tap(find.text('층·구역으로 입력'));
    await tester.pumpAndSettle();
    // Named for a screen reader only: the floors need the height.
    expect(find.text('최근에 주차한 곳'), findsNothing);
    expect(find.bySemanticsLabel('최근에 주차한 곳'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'B2 C24'), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'B2 C구역 24번'), findsOneWidget);
    final place = find.widgetWithText(ChoiceChip, 'B2 D구역 7번');
    await tester.tap(place);
    await tester.pumpAndSettle();
    bool chosen(String label) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
        .selected;
    String number() => tester
        .widget<TextField>(find.widgetWithText(TextField, '주차 번호 (선택)'))
        .controller!
        .text;
    expect(chosen('B2'), isTrue);
    expect(chosen('D'), isTrue);
    expect(number(), '7');
    await tester.tap(place);
    await tester.pumpAndSettle();
    expect(chosen('B2'), isFalse);
    expect(number(), isEmpty);
    // Typed values are never replaced by a tap on a place.
    await tester.ensureVisible(find.widgetWithText(TextField, '주차 번호 (선택)'));
    await tester.enterText(find.widgetWithText(TextField, '주차 번호 (선택)'), '9');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'B2 D구역 7번'), findsNothing);
  });

  testWidgets('a saved place is in view on a home that was scrolled', (
    tester,
  ) async {
    await showHome(
      tester,
      size: const Size(320, 568),
      textScale: 2,
      records: [written('small', 'B2 C24')],
    );
    await tester.drag(body, const Offset(0, -200));
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(
      find.descendant(of: body, matching: find.byType(Scrollable)).first,
    );
    expect(scroll.position.pixels, greaterThan(0));
    await tester.tap(find.widgetWithText(FilledButton, '주차 기록하기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '주차 위치'), 'B3 A1');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('체험 기록 저장'));
    await tester.tap(find.text('체험 기록 저장'));
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, 0);
    // The message that names the saved place lies over it for a moment.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text('B3 A1').hitTestable(), findsOneWidget);
  });

  testWidgets('320x568 with 2x text shows the record action unscrolled', (
    tester,
  ) async {
    for (final long in [false, true]) {
      await showHome(
        tester,
        size: const Size(320, 568),
        textScale: 2,
        topInset: 20,
        longValues: long,
        records: long ? null : [written('small', 'B2 C24')],
      );
      final record = find.widgetWithText(FilledButton, '주차 기록하기');
      expect(record.hitTestable(), findsOneWidget);
      expect(tester.getRect(record).top, greaterThan(0));
      expect(
        tester.getRect(record).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(NavigationBar)).top),
      );
      // The demo is still named, under the location.
      expect(
        tester.getRect(find.textContaining('체험 중')).top,
        greaterThan(tester.getRect(find.byType(HazardStripe).first).bottom),
      );
      if (!long) {
        final sign = tester.getRect(find.text('B2 C24'));
        expect(sign.bottom, lessThanOrEqualTo(tester.getRect(record).top));
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('320x568 with 2x text shows the last location unscrolled', (
    tester,
  ) async {
    await showHome(
      tester,
      size: const Size(320, 568),
      textScale: 2,
      topInset: 59,
      bottomInset: 34,
      records: [written('small', 'B2 C24')],
    );
    final place = find.text('B2 C24');
    expect(place.hitTestable(), findsOneWidget);
    expect(
      tester.getRect(place).bottom,
      lessThanOrEqualTo(
        tester.getRect(find.widgetWithText(FilledButton, '주차 기록하기')).top,
      ),
    );
  });

  testWidgets('a message stops growing with the text at 1.6x', (tester) async {
    await showHome(tester, textScale: 2);
    showMessage(tester.element(body), '저장했어요.');
    await tester.pumpAndSettle();
    expect(
      MediaQuery.textScalerOf(tester.element(find.text('저장했어요.'))).scale(10),
      closeTo(16, .01),
    );
  });

  testWidgets('320x568 with 2x text shows how to start adding the widget', (
    tester,
  ) async {
    await showHome(
      tester,
      size: const Size(320, 568),
      textScale: 2,
      topInset: 20,
      records: [written('small', 'B2 C24')],
    );
    await tester.ensureVisible(find.text('추가 방법 보기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('추가 방법 보기'));
    await tester.pumpAndSettle();
    final title = find.text('홈 화면에 주차 위치 두기');
    expect(
      MediaQuery.textScalerOf(tester.element(title)).scale(10),
      closeTo(13, .01),
    );
    final close = tester.getRect(find.text('닫기'));
    expect(
      tester.getRect(find.text('홈 화면의 빈 곳을 길게 눌러요.')).bottom,
      lessThanOrEqualTo(close.top),
    );
    await tester.ensureVisible(find.textContaining('다른 가족의 새 기록은'));
    await tester.pumpAndSettle();
    expect(find.textContaining('다른 가족의 새 기록은').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the record action is reachable at 320x568 with 2x text', (
    tester,
  ) async {
    await showHome(
      tester,
      size: const Size(320, 568),
      textScale: 2,
      topInset: 20,
      records: [written('small', 'B2 C24')],
    );
    double scaled(String text) =>
        MediaQuery.textScalerOf(tester.element(find.text(text))).scale(10);
    expect(scaled('마지막 주차 위치'), closeTo(13, .01));
    expect(scaled('내 기록'), closeTo(16, .01));
    await tester.drag(body, const Offset(0, -200));
    await tester.pumpAndSettle();
    final record = find.widgetWithText(FilledButton, '주차 기록하기');
    expect(
      tester.getRect(record).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(NavigationBar)).top),
    );
    await tester.tap(record);
    await tester.pumpAndSettle();
    expect(find.text('어디에 주차했나요?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('history search does not keep filtering after leaving the tab', (
    tester,
  ) async {
    await showHome(tester, bottomInset: 34);
    final bar = find.byType(NavigationBar);
    Future<void> open(String label) async {
      await tester.tap(find.descendant(of: bar, matching: find.text(label)));
      await tester.pumpAndSettle();
    }

    await open('주차 이력');
    await tester.enterText(find.byType(TextField), 'not-a-location');
    await tester.pumpAndSettle();
    expect(find.text('검색한 기록이 없어요'), findsOneWidget);
    await open('주차 위치');
    await open('주차 이력');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(find.text('검색한 기록이 없어요'), findsNothing);
    expect(find.text('C구역 · 24번'), findsOneWidget);
    // Tapping the open tab again resets the field and the list together.
    await tester.enterText(find.byType(TextField), 'not-a-location');
    await tester.pumpAndSettle();
    expect(find.text('검색한 기록이 없어요'), findsOneWidget);
    await open('주차 이력');
    expect(find.text('not-a-location'), findsNothing);
    expect(find.text('검색한 기록이 없어요'), findsNothing);
    expect(find.text('C구역 · 24번'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final scenario in [
    (size: const Size(320, 740), scale: 1.3, topInset: 59.0),
    (size: const Size(393, 852), scale: 1.3, topInset: 59.0),
    (size: const Size(320, 740), scale: 2.0, topInset: 59.0),
    (size: const Size(1024, 600), scale: 1.0, topInset: 24.0),
  ]) {
    testWidgets('header controls stay fixed while every tab scrolls at '
        '${scenario.size.width}px / ${scenario.scale}x', (tester) async {
      await showHome(
        tester,
        size: scenario.size,
        textScale: scenario.scale,
        topInset: scenario.topInset,
        bottomInset: 34,
      );
      const labels = ['주차 위치', '주차 이력', '우리 가족', '설정'];
      final refresh = find.byTooltip('최신 위치 새로고침');
      for (final label in labels) {
        final destination = scenario.size.width < wideLayoutBreakpoint
            ? find.descendant(
                of: find.byType(NavigationBar),
                matching: find.text(label),
              )
            : find.widgetWithText(ListTile, label);
        expect(destination.hitTestable(), findsOneWidget);
        await tester.tap(destination);
        await tester.pumpAndSettle();
        final scrollable = tester.state<ScrollableState>(
          find.descendant(of: body, matching: find.byType(Scrollable)).first,
        );
        expect(scrollable.position.pixels, 0, reason: '$label starts at top');
        final headerBefore = tester.getRect(header);
        final refreshBefore = tester.getRect(refresh);
        final viewport = tester.getRect(body);
        expect(headerBefore.top, greaterThanOrEqualTo(scenario.topInset));
        expect(viewport.top, greaterThanOrEqualTo(headerBefore.bottom));
        expect(viewport.height, greaterThan(100));
        expect(scrollable.position.maxScrollExtent, greaterThan(0));

        await tester.drag(body, const Offset(0, -220));
        await tester.pumpAndSettle();
        expect(scrollable.position.pixels, greaterThan(0));
        expect(tester.getRect(header), headerBefore);
        expect(tester.getRect(refresh), refreshBefore);
        expect(refresh.hitTestable(), findsOneWidget);
        expect(destination.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      expect(tester.takeException(), isNull);
    });
  }

  for (final scale in [1.3, 2.0]) {
    testWidgets(
      '320px home preserves long location and metadata at ${scale}x',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await showHome(
            tester,
            size: const Size(320, 740),
            textScale: scale,
            longValues: true,
          );
          expect(tester.takeException(), isNull);
          // The zone already ends in '구역', so the unit is not added again.
          expect(find.text('$longZone 구역'), findsNothing);
          for (final text in [longFloor, longZone, '$longSpot번']) {
            final field = find.text(text).first;
            await tester.ensureVisible(field);
            await tester.pumpAndSettle();
            expect(field.hitTestable(), findsOneWidget);
            expect(tester.takeException(), isNull);
          }
          for (final text in [
            note,
            formatDate(recordedAt),
            '$profileName님 기록',
          ]) {
            await tester.ensureVisible(find.text(text));
            await tester.pumpAndSettle();
            expect(find.bySemanticsLabel(text), findsOneWidget);
            expect(tester.takeException(), isNull);
          }
          final record = find.text('주차 기록하기');
          await tester.ensureVisible(record);
          await tester.pumpAndSettle();
          expect(record.hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          semantics.dispose();
        }
      },
    );
  }
}
