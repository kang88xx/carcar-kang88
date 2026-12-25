import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:carcar/app/theme.dart';
import 'package:carcar/core/app_controller.dart';
import 'package:carcar/core/models.dart';
import 'package:carcar/core/repository.dart';
import 'package:carcar/features/management.dart' show openFinding;
import 'package:carcar/features/parking_form.dart';
import 'package:carcar/shared/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FailingParkingRepository extends DemoParkingRepository {
  FailingParkingRepository(super.preferences);

  @override
  Future<ParkingRecord> save(
    String vehicleId,
    ParkingDraft draft,
    String key,
  ) async =>
      throw const AppException('연결을 확인하고 다시 시도해 주세요. 입력한 내용은 그대로 남아 있어요.');
}

/// The first request never answers, like a connection that stalls after it
/// was opened. Later requests reach the repository normally.
class StallingParkingRepository extends DemoParkingRepository {
  StallingParkingRepository(super.preferences);
  final keys = <String>[];

  @override
  Future<ParkingRecord> save(String vehicleId, ParkingDraft draft, String key) {
    keys.add(key);
    return keys.length == 1
        ? Completer<ParkingRecord>().future
        : super.save(vehicleId, draft, key);
  }
}

/// Local storage that reports itself as a signed-in account, to show the
/// wording a real family sees. It never claims a server round trip.
class SignedInParkingRepository extends DemoParkingRepository {
  SignedInParkingRepository(super.preferences);

  @override
  bool get isDemo => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AppController> openForm(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    bool longValuesWithSaveFailure = false,
    bool saveFails = false,
    FakeViewPadding padding = const FakeViewPadding(top: 59, bottom: 34),
    bool stallFirstSave = false,
    bool signedIn = false,
    bool structured = true,
    TargetPlatform platform = TargetPlatform.iOS,
    List<String>? customZones,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = padding;
    tester.view.viewPadding = padding;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('carcar/native'),
          (_) async => null,
        );
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final repository = longValuesWithSaveFailure || saveFails
        ? FailingParkingRepository(preferences)
        : stallFirstSave
        ? StallingParkingRepository(preferences)
        : signedIn
        ? SignedInParkingRepository(preferences)
        : DemoParkingRepository(preferences);
    await repository.initialize();
    if (customZones != null) {
      final vehicle = (await repository.vehicles()).single;
      await repository.updateApartment(
        vehicle.id,
        vehicle.apartment,
        vehicle.floors,
        customZones,
      );
    }
    if (longValuesWithSaveFailure) {
      final vehicle = (await repository.vehicles()).single;
      await repository.updateApartment(
        vehicle.id,
        vehicle.apartment,
        ['가나다라마바사아자차카타파하가나다라마바'],
        ['가나다라마바사아자차카타파하가나다라마바'],
      );
    }
    final controller = AppController(repository);
    await controller.initialize();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme().copyWith(platform: platform),
        home: Scaffold(
          body: SafeArea(
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () => openParkingForm(context, controller),
                child: const Text('기록 열기'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('기록 열기'));
    await tester.pumpAndSettle();
    if (structured) {
      await tester.ensureVisible(find.text('층·구역으로 입력'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('층·구역으로 입력'));
      await tester.pumpAndSettle();
    }
    return controller;
  }

  const pickerChannel = MethodChannel('plugins.flutter.io/image_picker');
  const nativeChannel = MethodChannel('carcar/native');

  // What the native reader returns: stacked lines of one size in mid-frame.
  List<Map<String, Object>> ocr(String text) => [
    for (final (index, line) in text.split('\n').indexed)
      {
        'text': line,
        'left': 0.3,
        'top': 0.4 + index * 0.08,
        'width': 0.4,
        'height': 0.06,
      },
  ];

  List<MethodCall> recordDisplayCalls({String Function()? recognize}) {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(nativeChannel, (call) async {
          calls.add(call);
          if (call.method == 'recognizeText') {
            return ocr(recognize?.call() ?? '');
          }
          if (call.method == 'startFinding') return true;
          return null;
        });
    return calls;
  }

  Iterable<String> labels(List<MethodCall> calls, String method) => calls
      .where((c) => c.method == method)
      .map((c) => c.arguments['locationLabel'] as String);

  testWidgets('one location is enough without choosing a floor or zone', (
    tester,
  ) async {
    final controller = await openForm(tester, structured: false);
    final calls = recordDisplayCalls();
    expect(find.widgetWithText(ChoiceChip, 'B1'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, '주차 위치'),
      '103동 정문 옆',
    );
    await tester.tap(find.text('체험 기록 저장'));
    await tester.pumpAndSettle();
    expect(controller.latest!.position, '103동 정문 옆');
    expect(controller.latest!.floor, isEmpty);
    expect(controller.latest!.zone, isEmpty);
    expect(labels(calls, 'updateSnapshot'), isNotEmpty);
    expect(labels(calls, 'updateSnapshot'), everyElement('103동 정문 옆'));
    expect(labels(calls, 'startFinding'), isEmpty);
    final preferences = await SharedPreferences.getInstance();
    unawaited(
      openFinding(
        tester.element(find.byType(Scaffold)),
        controller,
        preferences,
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('표시 시작'));
    await tester.tap(find.text('표시 시작'));
    await tester.pumpAndSettle();
    expect(labels(calls, 'startFinding'), ['103동 정문 옆']);
  });

  testWidgets('a retake replaces the first read and keeps it one tap away', (
    tester,
  ) async {
    final controller = await openForm(tester, structured: false);
    final original = controller.latest?.id;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var sign = '103동\nP-27';
    messenger.setMockMethodCallHandler(
      pickerChannel,
      (_) async => '/local/sign.jpg',
    );
    final calls = recordDisplayCalls(recognize: () => sign);
    final label = find.widgetWithText(TextField, '주차 위치');
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(label).controller!.text, '103동 P-27');
    sign = '정문 옆';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    // The second photo is a retake: its read replaces the first one, which
    // stays within reach as chips.
    expect(tester.widget<TextField>(label).controller!.text, '정문 옆');
    for (final line in ['103동', 'P-27']) {
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, line))
            .selected,
        isFalse,
      );
    }
    await tester.tap(find.widgetWithText(ChoiceChip, '103동'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(label).controller!.text, '정문 옆 103동');
    expect(controller.latest?.id, original);
    expect(labels(calls, 'updateSnapshot'), isEmpty);
    expect(labels(calls, 'startFinding'), isEmpty);
    await tester.enterText(label, '103동 P-27 서문 옆');
    await tester.tap(find.text('체험 기록 저장'));
    await tester.pumpAndSettle();
    expect(controller.latest!.position, '103동 P-27 서문 옆');
    expect(labels(calls, 'updateSnapshot'), isNotEmpty);
    expect(labels(calls, 'updateSnapshot'), everyElement('103동 P-27 서문 옆'));
    expect(labels(calls, 'startFinding'), isEmpty);
  });

  testWidgets('a place too long for a chip is shown whole in its own fill', (
    tester,
  ) async {
    final font = FontLoader('NotoSansKR')
      ..addFont(rootBundle.load('assets/fonts/NotoSansKR-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/NotoSansKR-Bold.ttf'));
    await font.load();
    final semantics = tester.ensureSemantics();
    await openForm(
      tester,
      size: const Size(320, 568),
      textScale: 2,
      structured: false,
    );
    const places = ['정문 옆 분수대 벤치 앞', '롯데백화점 본점 지하 3층 에스컬레이터 옆'];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      pickerChannel,
      (_) async => '/local/sign.jpg',
    );
    recordDisplayCalls(recognize: () => ['B2', ...places].join('\n'));
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'B2'), findsOneWidget);
    final field = find.widgetWithText(TextField, '주차 위치');
    String written() => tester.widget<TextField>(field).controller!.text;
    for (final (index, place) in places.indexed) {
      final row = find.ancestor(
        of: find.text(place),
        matching: find.byType(InkWell),
      );
      expect(row, findsOneWidget);
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: row, matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(paragraph.maxLines, isNull);
      expect(
        paragraph.size.height,
        greaterThan(
          paragraph.getFullHeightForCaret(const TextPosition(offset: 0)) *
              (index + 1.5),
        ),
      );
      final fill = tester.getRect(
        find.ancestor(of: row, matching: find.byType(Material)).first,
      );
      final text = paragraph.localToGlobal(Offset.zero) & paragraph.size;
      expect(fill.contains(text.topLeft), isTrue);
      expect(fill.contains(text.bottomRight), isTrue);
      final before = written().contains(place);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(written().contains(place), !before);
      expect(
        tester.getSemantics(find.bySemanticsLabel(place)),
        isSemantics(
          isButton: true,
          hasSelectedState: true,
          isSelected: !before,
        ),
      );
    }
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('a typed location clears with one tap', (tester) async {
    await openForm(tester, structured: false);
    final field = find.widgetWithText(TextField, '주차 위치');
    expect(find.byTooltip('위치 지우기'), findsNothing);
    await tester.enterText(field, '동문 P-03');
    await tester.pumpAndSettle();
    final clear = find.byTooltip('위치 지우기');
    expect(clear.hitTestable(), findsOneWidget);
    expect(tester.getSize(clear).shortestSide, greaterThanOrEqualTo(48));
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    expect(find.byTooltip('위치 지우기'), findsNothing);
    // Emptied, the form offers the places of the demo's own records again.
    expect(find.text('최근에 주차한 곳'), findsOneWidget);
    await tester.tap(find.text('체험 기록 저장'));
    await tester.pumpAndSettle();
    expect(find.text('주차 위치를 입력해 주세요.'), findsOneWidget);
  });

  testWidgets('a busy photo fills only the sign and offers the other lines', (
    tester,
  ) async {
    final controller = await openForm(tester, structured: false);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      pickerChannel,
      (_) async => '/local/busy.jpg',
    );
    Map<String, Object> at(String text, double top, double height) => {
      'text': text,
      'left': 0.3,
      'top': top,
      'width': 0.4,
      'height': height,
    };
    messenger.setMockMethodCallHandler(
      nativeChannel,
      (call) async => call.method == 'recognizeText'
          ? [
              at('출구 EXIT', 0.05, 0.03),
              at('B2', 0.36, 0.12),
              at('C24', 0.5, 0.1),
              at('D07', 0.8, 0.04),
              at('관리사무소 02-123-4567', 0.9, 0.02),
            ]
          : null,
    );
    final label = find.widgetWithText(TextField, '주차 위치');
    String location() => tester.widget<TextField>(label).controller!.text;
    bool chosen(String line) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, line))
        .selected;
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), 'B2 C24');
    expect(chosen('B2'), isTrue);
    expect(chosen('C24'), isTrue);
    // Another pillar in the frame is one tap away; the exit sign and the
    // phone number are not places and are not offered beside a found sign.
    expect(chosen('D07'), isFalse);
    expect(find.widgetWithText(ChoiceChip, '출구 EXIT'), findsNothing);
    expect(find.textContaining('4567'), findsNothing);
    expect(find.text('사진에서 읽은 글자'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'C24'));
    await tester.pumpAndSettle();
    expect(location(), 'B2');
    expect(chosen('C24'), isFalse);
    await tester.tap(find.widgetWithText(ChoiceChip, 'D07'));
    await tester.pumpAndSettle();
    expect(location(), 'B2 D07');
    await tester.enterText(label, 'B2');
    await tester.pumpAndSettle();
    expect(chosen('D07'), isFalse);

    await tester.tap(find.text('체험 기록 저장'));
    await tester.pumpAndSettle();
    expect(controller.latest!.position, 'B2');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a retake keeps the first guess addable and adds no repeat', (
    tester,
  ) async {
    await openForm(tester, structured: false);
    var sign = '관리동 앞';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pickerChannel, (_) async => '/local/a.jpg');
    recordDisplayCalls(recognize: () => sign);
    final label = find.widgetWithText(TextField, '주차 위치');
    String location() => tester.widget<TextField>(label).controller!.text;
    bool chosen(String line) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, line))
        .selected;
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), '관리동 앞');
    expect(find.byType(ChoiceChip), findsNothing);

    sign = 'B2\nC24';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), 'B2 C24');
    expect(chosen('관리동 앞'), isFalse);
    await tester.tap(find.widgetWithText(ChoiceChip, '관리동 앞'));
    await tester.pumpAndSettle();
    expect(location(), 'B2 C24 관리동 앞');
    await tester.tap(find.widgetWithText(ChoiceChip, '관리동 앞'));
    await tester.pumpAndSettle();
    expect(location(), 'B2 C24');

    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), 'B2 C24');
    expect(chosen('B2'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the photo is shown beside what was read from it', (
    tester,
  ) async {
    await openForm(tester, structured: false);
    // The smallest PNG there is, standing in for the picture of a pillar.
    final file = File('${Directory.systemTemp.path}/carcar-test-sign.png');
    await tester.runAsync(
      () => file.writeAsBytes(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
          'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
        ),
      ),
    );
    addTearDown(() => file.existsSync() ? file.deleteSync() : null);
    var path = file.path;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pickerChannel, (_) async => path);
    recordDisplayCalls(recognize: () => 'B2\nC24');
    final preview = find.bySemanticsLabel('촬영한 사진 크게 보기');
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    // The read location never waits for the picture.
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, '주차 위치'))
          .controller!
          .text,
      'B2 C24',
    );
    // Reading a file takes several steps outside the fake clock.
    for (var round = 0; round < 40 && preview.evaluate().isEmpty; round++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    expect(preview, findsOneWidget);
    expect(find.textContaining('사진에서 읽은 위치예요'), findsOneWidget);
    expect(tester.getSize(preview).shortestSide, greaterThanOrEqualTo(48));

    await tester.tap(preview);
    await tester.pumpAndSettle();
    expect(find.byTooltip('사진 닫기'), findsOneWidget);
    await tester.tap(find.byTooltip('사진 닫기'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('사진 닫기'), findsNothing);
    expect(find.text('어디에 주차했나요?'), findsOneWidget);

    // A picture that cannot be read leaves the plain notice, not a stale one.
    path = '/local/missing.jpg';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(preview, findsNothing);
    expect(find.textContaining('사진에서 읽은 위치예요'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a floor sign and a bay sign from two photos add up', (
    tester,
  ) async {
    await openForm(tester, structured: false);
    var sign = 'B2';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pickerChannel, (_) async => '/local/a.jpg');
    recordDisplayCalls(recognize: () => sign);
    final label = find.widgetWithText(TextField, '주차 위치');
    String location() => tester.widget<TextField>(label).controller!.text;
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), 'B2');
    sign = 'C24';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), 'B2 C24');
    // A third photo of another bay is a retake of the whole place.
    sign = 'B3\nD07';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), 'B3 D07');

    // The bay first and the floor second read the same way round.
    await tester.tap(find.byTooltip('위치 지우기'));
    await tester.pumpAndSettle();
    sign = 'C24';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), 'C24');
    sign = 'B2';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), 'B2 C24');
  });

  testWidgets('chips taken from a photo go with a retake', (tester) async {
    await openForm(tester, structured: false);
    var sign = 'B2\nC24';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pickerChannel, (_) async => '/local/a.jpg');
    recordDisplayCalls(recognize: () => sign);
    final label = find.widgetWithText(TextField, '주차 위치');
    String location() => tester.widget<TextField>(label).controller!.text;
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    sign = 'B3\nD07';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), 'B3 D07');
    // A line of the first photo is brought back, then a third photo is taken.
    await tester.tap(find.widgetWithText(ChoiceChip, 'C24'));
    await tester.pumpAndSettle();
    expect(location(), 'B3 D07 C24');
    sign = 'B1\nE10';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), 'B1 E10');

    // Words typed where a photo line was are typed words.
    await tester.enterText(label, 'B1 기둥 뒤');
    await tester.pumpAndSettle();
    // B1 is still the photo's floor, so a bay sign adds to it ...
    sign = 'A11';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), 'B1 기둥 뒤 A11');
    // ... and a whole new place replaces both, leaving the typed words.
    sign = 'B2\nC24';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), '기둥 뒤 B2 C24');
  });

  testWidgets('a building first and a floor second add up floor first', (
    tester,
  ) async {
    await openForm(tester, structured: false);
    var sign = '103동';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pickerChannel, (_) async => '/local/a.jpg');
    recordDisplayCalls(recognize: () => sign);
    final label = find.widgetWithText(TextField, '주차 위치');
    String location() => tester.widget<TextField>(label).controller!.text;
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    sign = 'B2';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), 'B2 103동');
    // A read with two floors in it is a place of its own, not a bay to add.
    await tester.tap(find.byTooltip('위치 지우기'));
    await tester.pumpAndSettle();
    sign = 'B2';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    sign = 'B3\nF13';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), 'B3 F13');
  });

  testWidgets('typed words survive every photo', (tester) async {
    await openForm(tester, structured: false);
    var sign = 'B2';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pickerChannel, (_) async => '/local/a.jpg');
    recordDisplayCalls(recognize: () => sign);
    final label = find.widgetWithText(TextField, '주차 위치');
    String location() => tester.widget<TextField>(label).controller!.text;
    await tester.enterText(label, '정문 옆');
    await tester.pumpAndSettle();
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), '정문 옆 B2');
    sign = 'B3';
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(location(), '정문 옆 B3');
  });

  testWidgets('a photo of notices and a number plate fills nothing in', (
    tester,
  ) async {
    await openForm(tester, structured: false);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pickerChannel, (_) async => '/local/a.jpg');
    recordDisplayCalls(recognize: () => '전기차 충전구역\n123가 4567');
    final label = find.widgetWithText(TextField, '주차 위치');
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(label).controller!.text, isEmpty);
    expect(find.textContaining('위치 표지판을 찾지 못했어요'), findsOneWidget);
    // The notice can still be taken on purpose; the plate is never offered.
    expect(find.widgetWithText(ChoiceChip, '전기차 충전구역'), findsOneWidget);
    expect(find.textContaining('4567'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, '전기차 충전구역'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(label).controller!.text, '전기차 충전구역');
  });

  testWidgets('a line inside a longer line is not shown as chosen', (
    tester,
  ) async {
    await openForm(tester, structured: false);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      pickerChannel,
      (_) async => '/local/a.jpg',
    );
    Map<String, Object> at(String text, double top, double height) => {
      'text': text,
      'left': 0.3,
      'top': top,
      'width': 0.4,
      'height': height,
    };
    messenger.setMockMethodCallHandler(
      nativeChannel,
      (call) async => call.method == 'recognizeText'
          ? [at('A 구역', 0.4, 0.12), at('구역', 0.05, 0.03), at('A', 0.9, 0.03)]
          : null,
    );
    final label = find.widgetWithText(TextField, '주차 위치');
    bool chosen(String line) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, line))
        .selected;
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(label).controller!.text, 'A 구역');
    expect(chosen('A 구역'), isTrue);
    expect(chosen('구역'), isFalse);
    expect(chosen('A'), isFalse);

    // Typing a line back in selects it again instead of adding a second copy.
    await tester.enterText(label, 'A 구');
    await tester.pumpAndSettle();
    expect(chosen('A 구역'), isFalse);
    await tester.enterText(label, 'A 구역');
    await tester.pumpAndSettle();
    expect(chosen('A 구역'), isTrue);
    await tester.tap(find.widgetWithText(ChoiceChip, '구역'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(label).controller!.text, 'A 구역 구역');
    await tester.tap(find.widgetWithText(ChoiceChip, '구역'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(label).controller!.text, 'A 구역');
    expect(chosen('A 구역'), isTrue);
  });

  testWidgets('failed freeform save leaves widget and finding untouched', (
    tester,
  ) async {
    final controller = await openForm(
      tester,
      structured: false,
      saveFails: true,
    );
    final before = controller.latest?.id;
    final calls = recordDisplayCalls();
    await tester.enterText(find.widgetWithText(TextField, '주차 위치'), '동문 P-03');
    await tester.tap(find.text('체험 기록 저장'));
    await tester.pumpAndSettle();
    expect(find.textContaining('연결을 확인하고 다시 시도해 주세요.'), findsOneWidget);
    expect(controller.latest?.id, before);
    expect(labels(calls, 'updateSnapshot'), isEmpty);
    expect(labels(calls, 'startFinding'), isEmpty);
  });

  testWidgets(
    'camera suggestions outside presets can be edited before saving',
    (tester) async {
      final controller = await openForm(tester);
      final latest = controller.latest?.id;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(pickerChannel, (call) async {
        expect(call.method, 'pickImage');
        return '/local/test-sign.jpg';
      });
      messenger.setMockMethodCallHandler(nativeChannel, (call) async {
        if (call.method != 'recognizeText') return null;
        expect(call.arguments['path'], '/local/test-sign.jpg');
        return ocr('B8\nZ42');
      });
      await tester.tap(find.text('표지판 촬영'));
      await tester.pumpAndSettle();
      expect(controller.latest?.id, latest);
      Finder field(String label) => find.widgetWithText(TextField, label);
      String value(String label) =>
          tester.widget<TextField>(field(label)).controller!.text;
      expect(value('층수'), 'B8');
      expect(value('구역'), 'Z');
      expect(value('주차 번호 (선택)'), '42');
      await tester.ensureVisible(field('구역'));
      await tester.enterText(field('구역'), '북문 옆');
      expect(controller.latest?.id, latest);
      await tester.tap(find.text('체험 기록 저장'));
      await tester.pumpAndSettle();
      expect(controller.latest!.floor, 'B8');
      expect(controller.latest!.zone, '북문 옆');
      expect(controller.latest!.spot, '42');
      expect(controller.vehicle!.zones, isNot(contains('북문 옆')));
    },
  );

  testWidgets('the camera icon keeps its distance from large text', (
    tester,
  ) async {
    await openForm(tester, textScale: 2, structured: false);
    expect(
      tester.getRect(find.text('표지판 촬영')).left -
          tester.getRect(find.byIcon(Icons.photo_camera_outlined)).right,
      8,
    );
  });

  testWidgets('a photo replaces a place picked by floor and zone', (
    tester,
  ) async {
    await openForm(tester);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pickerChannel, (_) async => '/tmp/none.jpg');
    recordDisplayCalls(recognize: () => 'B5');
    await tester.tap(find.widgetWithText(ChoiceChip, 'B2 C구역 24번'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    String value(String label) => tester
        .widget<TextField>(find.widgetWithText(TextField, label))
        .controller!
        .text;
    expect(value('층수'), 'B5');
    // Nothing of the old place is mixed into the new one.
    expect(value('구역'), isEmpty);
    expect(value('주차 번호 (선택)'), isEmpty);
  });

  testWidgets('cancelled camera leaves manual custom location available', (
    tester,
  ) async {
    final controller = await openForm(tester);
    final latest = controller.latest?.id;
    var pickerCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pickerChannel, (call) async {
          pickerCalls++;
          return null;
        });
    await tester.tap(find.text('표지판 촬영'));
    await tester.pumpAndSettle();
    expect(pickerCalls, 1);
    expect(controller.latest?.id, latest);
    await tester.tap(find.text('층·구역 직접 쓰기'));
    await tester.pumpAndSettle();
    for (final entry in [('층수', '옥상'), ('구역', '동쪽 입구')]) {
      final field = find.widgetWithText(TextField, entry.$1);
      await tester.ensureVisible(field);
      await tester.enterText(field, entry.$2);
    }
    await tester.tap(find.text('체험 기록 저장'));
    await tester.pumpAndSettle();
    expect(controller.latest!.floor, '옥상');
    expect(controller.latest!.zone, '동쪽 입구');
  });

  testWidgets(
    'unmatched sign leaves editable fields and existing record intact',
    (tester) async {
      final controller = await openForm(tester);
      final original = controller.latest?.id;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        pickerChannel,
        (_) async => '/local/unclear-sign.jpg',
      );
      messenger.setMockMethodCallHandler(
        nativeChannel,
        (call) async =>
            call.method == 'recognizeText' ? ocr('엘리베이터 입구 안내') : null,
      );
      await tester.tap(find.text('표지판 촬영'));
      await tester.pumpAndSettle();
      for (final label in ['층수', '구역']) {
        final field = tester.widget<TextField>(
          find.widgetWithText(TextField, label),
        );
        expect(field.enabled, isTrue);
        expect(field.controller!.text, isEmpty);
      }
      await tester.tap(find.text('사진에서 읽은 글자'));
      await tester.pumpAndSettle();
      expect(find.text('엘리베이터 입구 안내'), findsOneWidget);
      expect(controller.latest?.id, original);
    },
  );

  testWidgets(
    'a second sign fills the zone and space alongside the first floor',
    (tester) async {
      final controller = await openForm(tester);
      final original = controller.latest?.id;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var sign = 'B8';
      messenger.setMockMethodCallHandler(
        pickerChannel,
        (_) async => '/local/sign.jpg',
      );
      messenger.setMockMethodCallHandler(
        nativeChannel,
        (call) async => call.method == 'recognizeText' ? ocr(sign) : null,
      );
      String value(String label) => tester
          .widget<TextField>(find.widgetWithText(TextField, label))
          .controller!
          .text;
      await tester.tap(find.text('표지판 촬영'));
      await tester.pumpAndSettle();
      expect(value('층수'), 'B8');
      expect(value('구역'), isEmpty);
      sign = 'Z42';
      await tester.tap(find.text('표지판 촬영'));
      await tester.pumpAndSettle();
      expect(value('층수'), 'B8');
      expect(value('구역'), 'Z');
      expect(value('주차 번호 (선택)'), '42');
      expect(controller.latest?.id, original);
    },
  );

  for (final width in [320.0, 393.0]) {
    testWidgets(
      'iOS ${width}px keeps every floor and zone choice 48px and in reach',
      (tester) async {
        await openForm(tester, size: Size(width, 852), textScale: 1.3);
        expect(find.text('지상'), findsOneWidget);
        expect(find.text('지하'), findsOneWidget);
        expect(find.widgetWithText(ChoiceChip, 'B6'), findsNothing);
        // Six zones across would be under 48px wide inside a 320px sheet.
        final zoneRows = width - 32 < 308
            ? [
                ['A', 'B', 'C'],
                ['D', 'E', 'F'],
                ['가', '나', '다'],
                ['라', '마', '바'],
              ]
            : [
                ['A', 'B', 'C', 'D', 'E', 'F'],
                ['가', '나', '다', '라', '마', '바'],
              ];
        for (final row in [
          ['F1', 'F2', 'F3', 'F4', 'F5'],
          ['B1', 'B2', 'B3', 'B4', 'B5'],
          ...zoneRows,
        ]) {
          final chips = row.map(
            (label) => find.widgetWithText(ChoiceChip, label),
          );
          await tester.ensureVisible(chips.first);
          await tester.pumpAndSettle();
          final bounds = chips.map(tester.getRect).toList();
          expect(
            bounds.every((rect) => (rect.top - bounds.first.top).abs() < 1),
            isTrue,
          );
          for (final chip in chips) {
            expect(tester.getSize(chip).width, greaterThanOrEqualTo(48));
            // The fill itself, not only the area that takes the tap.
            final fill = find
                .descendant(of: chip, matching: find.byType(Material))
                .first;
            expect(tester.getSize(fill).height, 48);
          }
          expect(bounds.first.left, greaterThanOrEqualTo(16));
          expect(bounds.last.right, lessThanOrEqualTo(width - 16));
        }
        expect(find.widgetWithText(TextField, '가족에게 남길 메모 (선택)'), findsNothing);
        expect(find.text('층수와 구역을 선택해 주세요.'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final zone in ['F', '바']) {
    testWidgets('iOS form saves the $zone zone with no memo', (tester) async {
      final controller = await openForm(tester, size: const Size(393, 852));
      for (final label in ['F5', zone]) {
        final choice = find.widgetWithText(ChoiceChip, label);
        await tester.ensureVisible(choice);
        await tester.tap(choice);
        await tester.pumpAndSettle();
      }
      final save = find.text('체험 기록 저장');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.byType(ParkingForm), findsNothing);
      expect(controller.latest!.floor, 'F5');
      expect(controller.latest!.zone, zone);
      expect(controller.latest!.note, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('short custom Korean zones remain distinguishable at 320px', (
    tester,
  ) async {
    final controller = await openForm(
      tester,
      size: const Size(320, 740),
      textScale: 1.3,
      customZones: ['동문앞', '동문뒤'],
    );
    final floor = find.widgetWithText(ChoiceChip, 'F1');
    await tester.ensureVisible(floor);
    await tester.pumpAndSettle();
    await tester.tap(floor);
    for (final label in ['동문앞', '동문뒤']) {
      final choice = find.widgetWithText(ChoiceChip, label);
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.text(label)).width, greaterThan(100));
      await tester.tap(choice);
      await tester.pumpAndSettle();
    }
    final save = find.text('체험 기록 저장');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(controller.latest!.zone, '동문뒤');
    expect(tester.takeException(), isNull);
  });

  testWidgets('parking number keeps its limit without a visible counter', (
    tester,
  ) async {
    await openForm(tester);
    final spot = find.widgetWithText(TextField, '주차 번호 (선택)');
    await tester.ensureVisible(spot);
    await tester.enterText(spot, '1' * 30);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(spot).controller!.text, '1' * 20);
    expect(find.textContaining(RegExp(r'^\d+\s*/\s*\d+$')), findsNothing);
  });

  testWidgets('sheet shows the question and the demo note, not the car name', (
    tester,
  ) async {
    final controller = await openForm(tester);
    expect(find.text('어디에 주차했나요?'), findsOneWidget);
    expect(find.text(controller.vehicle!.name), findsNothing);
    expect(find.text('체험 기록 저장'), findsOneWidget);
    expect(find.text('이 기기에만 저장돼요.'), findsOneWidget);
  });

  testWidgets('real account has no caption and saves a typed unit once', (
    tester,
  ) async {
    final controller = await openForm(tester, signedIn: true);
    expect(find.text('저장 후 가족과 위치를 공유해요.'), findsNothing);
    expect(find.text('이 기기에만 저장돼요.'), findsNothing);
    expect(find.text(controller.vehicle!.name), findsNothing);
    for (final label in ['B3', 'D']) {
      final choice = find.widgetWithText(ChoiceChip, label);
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
    }
    final spot = find.widgetWithText(TextField, '주차 번호 (선택)');
    await tester.ensureVisible(spot);
    await tester.enterText(spot, '24번');
    await tester.pumpAndSettle();
    final save = find.text('주차 기록 저장');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.byType(ParkingForm), findsNothing);
    expect(controller.latest!.spot, '24번');
    expect(find.text('B3 · D구역 · 24번에 주차 기록을 저장했어요.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'iPhone opens digits for the parking number, Android keeps text',
    (tester) async {
      final spot = find.widgetWithText(TextField, '주차 번호 (선택)');
      await openForm(tester);
      expect(
        tester.widget<TextField>(spot).keyboardType,
        const TextInputType.numberWithOptions(signed: true),
      );
      await tester.pumpWidget(const SizedBox());
      await openForm(tester, platform: TargetPlatform.android);
      expect(tester.widget<TextField>(spot).keyboardType, TextInputType.text);
    },
  );

  testWidgets('save stays visible while parking fields scroll', (tester) async {
    await openForm(tester);
    final save = find.text('체험 기록 저장');
    expect(save.hitTestable(), findsOneWidget);
    final initialY = tester.getCenter(save).dy;
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    expect(save.hitTestable(), findsOneWidget);
    expect(tester.getCenter(save).dy, initialY);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('층수를 선택해 주세요.').hitTestable(), findsOneWidget);
    // A missing floor is not a connection problem.
    expect(find.byIcon(Icons.wifi_off_rounded), findsNothing);
    expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('haptics', () {
    late List<String> felt;
    setUp(() {
      felt = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              felt.add(call.arguments as String);
            }
            return null;
          });
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    const click = 'HapticFeedbackType.selectionClick';
    const success = 'HapticFeedbackType.successNotification';
    Future<void> choose(WidgetTester tester, String label) async {
      final choice = find.widgetWithText(ChoiceChip, label);
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
    }

    testWidgets('a floor or zone chip clicks once for each change', (
      tester,
    ) async {
      await openForm(tester);
      expect(felt, isEmpty);
      await choose(tester, 'B2');
      expect(felt, [click]);
      // The same chip again changes nothing.
      await choose(tester, 'B2');
      expect(felt, [click]);
      await choose(tester, 'C');
      await choose(tester, 'B3');
      expect(felt, [click, click, click]);
    });

    testWidgets('success is felt only once the save is confirmed', (
      tester,
    ) async {
      await openForm(tester, stallFirstSave: true);
      await choose(tester, 'B3');
      await choose(tester, 'D');
      final save = find.text('체험 기록 저장');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pump(const Duration(seconds: 14));
      // Sent but unanswered, then timed out: nothing claims success.
      expect(felt, [click, click]);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byType(ParkingForm), findsOneWidget);
      expect(felt, [click, click]);
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.byType(ParkingForm), findsNothing);
      expect(felt, [click, click, success]);
    });
  });

  testWidgets('stalled save unlocks the sheet with the chosen floor and zone', (
    tester,
  ) async {
    final controller = await openForm(tester, stallFirstSave: true);
    final repository = controller.repository as StallingParkingRepository;
    final confirmed = controller.latest?.id;
    for (final label in ['B3', 'D']) {
      final choice = find.widgetWithText(ChoiceChip, label);
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
    }
    VoidCallback? close() => tester
        .widget<RoundCloseButton>(find.byType(RoundCloseButton))
        .onPressed;
    final save = find.text('체험 기록 저장');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump(const Duration(seconds: 14));
    // Still waiting for the server: locked, and nothing claims success.
    expect(controller.saving, isTrue);
    expect(close(), isNull);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(controller.saving, isFalse);
    expect(controller.latest?.id, confirmed);
    expect(find.textContaining('저장했어요'), findsNothing);
    expect(find.byType(ParkingForm), findsOneWidget);
    expect(
      find.text('저장됐는지 확인하지 못했어요. 입력한 내용은 그대로 있어요. 다시 저장해 주세요.'),
      findsOneWidget,
    );
    for (final label in ['B3', 'D']) {
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
            .selected,
        isTrue,
      );
    }
    expect(close(), isNotNull);
    // The same draft goes out again under the same idempotency key.
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.byType(ParkingForm), findsNothing);
    expect(repository.keys, hasLength(2));
    expect(repository.keys[1], repository.keys[0]);
    expect(controller.latest!.floor, 'B3');
    expect(controller.latest!.zone, 'D');
    expect(tester.takeException(), isNull);
  });

  testWidgets('375x667: a save error never pushes the save button away', (
    tester,
  ) async {
    const size = Size(375, 667);
    await openForm(
      tester,
      size: size,
      padding: const FakeViewPadding(top: 20),
      saveFails: true,
    );
    for (final label in ['B2', 'C']) {
      final choice = find.widgetWithText(ChoiceChip, label);
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
    }
    final fields = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byType(Dialog),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('체험 기록 저장'));
    await tester.pumpAndSettle();
    // Message and button sit below the scrolling fields, both on screen
    // without the user having to scroll for the button to press again.
    final error = find.text('연결을 확인하고 다시 시도해 주세요. 입력한 내용은 그대로 남아 있어요.');
    expect(error.hitTestable(), findsOneWidget);
    final button = find.byType(FilledButton);
    expect(
      find.descendant(of: find.byWidget(fields.widget), matching: button),
      findsNothing,
    );
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(size.height));
    expect(button.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large text and keyboard keep draft and save reachable', (
    tester,
  ) async {
    final controller = await openForm(
      tester,
      size: const Size(320, 640),
      textScale: 2,
    );
    for (final label in ['B3', 'D']) {
      final choice = find.widgetWithText(ChoiceChip, label);
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
    }
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final spot = find.widgetWithText(TextField, '주차 번호 (선택)');
    await tester.ensureVisible(spot);
    await tester.enterText(spot, '52');
    await tester.pumpAndSettle();
    expect(find.text('B3 · D구역 · 52번'), findsNothing);
    expect(find.widgetWithText(TextField, '가족에게 남길 메모 (선택)'), findsNothing);
    final save = find.text('체험 기록 저장');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    expect(save.hitTestable(), findsOneWidget);
    expect(find.byTooltip('기록 창 닫기').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.byType(ParkingForm), findsNothing);
    expect(controller.latest!.spot, '52');
    expect(controller.latest!.note, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'long confirmation and save error remain usable on a small phone',
    (tester) async {
      const longValue = '가나다라마바사아자차카타파하가나다라마바';
      expect(longValue.runes.length, 20);
      await openForm(
        tester,
        size: const Size(320, 740),
        textScale: 1.3,
        longValuesWithSaveFailure: true,
      );
      final choices = find.widgetWithText(ChoiceChip, longValue);
      for (var index = 0; index < 2; index++) {
        await tester.ensureVisible(choices.at(index));
        await tester.tap(choices.at(index));
        await tester.pumpAndSettle();
      }
      final spot = find.widgetWithText(TextField, '주차 번호 (선택)');
      await tester.ensureVisible(spot);
      await tester.enterText(spot, longValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final save = find.text('체험 기록 저장');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      expect(save.hitTestable(), findsOneWidget);
      await tester.tap(save);
      await tester.pumpAndSettle();
      final error = find.text('연결을 확인하고 다시 시도해 주세요. 입력한 내용은 그대로 남아 있어요.');
      await tester.ensureVisible(error);
      await tester.pumpAndSettle();
      expect(error.hitTestable(), findsOneWidget);
      expect(tester.widget<TextField>(spot).controller!.text, longValue);
      expect(find.byTooltip('기록 창 닫기').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
