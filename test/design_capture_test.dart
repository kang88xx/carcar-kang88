import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:carcar/app/theme.dart';
import 'package:carcar/core/app_controller.dart';
import 'package:carcar/core/models.dart';
import 'package:carcar/core/repository.dart';
import 'package:carcar/features/auth_screen.dart';
import 'package:carcar/features/shell.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Renders every screen with the bundled fonts and real shadows so the design
/// can be reviewed as images. This is Flutter rendering under iOS layout
/// settings, not an iOS runtime test.
///
/// flutter test test/design_capture_test.dart \
///   --dart-define=CAPTURE_DESIGN=true --dart-define=CAPTURE_DIR=/some/dir
class _SignedOutAuth implements GoTrueClient {
  @override
  User? get currentUser => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SignedOutClient implements SupabaseClient {
  @override
  final GoTrueClient auth = _SignedOutAuth();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Local storage that reads like a signed-in family, to show the wording and
/// states a real account sees. It never claims a server round trip.
class _FamilyRepository extends DemoParkingRepository {
  _FamilyRepository(super.preferences, {this.owner = true});
  final bool owner;
  @override
  bool get isDemo => false;
  @override
  Future<List<FamilyMember>> members(String vehicleId) async => [
    FamilyMember(id: userId, name: '민수', owner: owner),
    FamilyMember(id: 'mom', name: '엄마', owner: !owner),
    const FamilyMember(id: 'dad', name: '아빠', owner: false),
  ];
  @override
  Future<Map<String, dynamic>> invite(String vehicleId) async => {
    'code': 'ABCD-EFGH-JKLM',
    'expires_at': DateTime(2026, 12, 24, 9, 30).toIso8601String(),
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const capture = bool.fromEnvironment('CAPTURE_DESIGN');
  const outputPath = String.fromEnvironment(
    'CAPTURE_DIR',
    defaultValue: 'build/design-capture',
  );
  const nativeChannel = MethodChannel('carcar/native');
  const pickerChannel = MethodChannel('plugins.flutter.io/image_picker');
  final photoPath = '${Directory.systemTemp.path}/carcar-design-sign.png';

  setUpAll(() async {
    if (!capture) return;
    final text = FontLoader('NotoSansKR')
      ..addFont(rootBundle.load('assets/fonts/NotoSansKR-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/NotoSansKR-Bold.ttf'));
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await Future.wait([text.load(), icons.load()]);
    // A stand-in for the photo of a pillar, so the form shows its preview.
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 600, 800),
      Paint()..color = const Color(0xFF5B5F66),
    );
    canvas.drawRect(
      const Rect.fromLTWH(170, 0, 260, 800),
      Paint()..color = const Color(0xFFB9BDC2),
    );
    canvas.drawRect(
      const Rect.fromLTWH(170, 250, 260, 250),
      Paint()..color = const Color(0xFF1F56C8),
    );
    final sign =
        (ui.ParagraphBuilder(
                ui.ParagraphStyle(
                  textAlign: TextAlign.center,
                  fontFamily: 'NotoSansKR',
                  fontWeight: FontWeight.w700,
                  fontSize: 92,
                  height: 1.15,
                ),
              )
              ..pushStyle(ui.TextStyle(color: Colors.white))
              ..addText('B2\nC24'))
            .build()
          ..layout(const ui.ParagraphConstraints(width: 260));
    canvas.drawParagraph(sign, const Offset(170, 262));
    final image = await recorder.endRecording().toImage(600, 800);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(photoPath).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });

  /// Lets the photo's bytes and its decoding finish outside the fake clock.
  /// Reading a file takes several steps, each resumed by a pump.
  Future<void> photoShown(WidgetTester tester) async {
    final shown = find.bySemanticsLabel('촬영한 사진 크게 보기');
    for (var round = 0; round < 20; round++) {
      await tester.pumpAndSettle();
      if (round > 2 && shown.evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    }
    for (var round = 0; round < 3; round++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
    }
    expect(shown, findsOneWidget);
  }

  final boundaryKey = GlobalKey();

  Future<void> save(
    WidgetTester tester,
    String name, {
    bool settle = true,
  }) async {
    // A button that keeps spinning behind an open sheet never settles.
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 600));
    }
    expect(tester.takeException(), isNull, reason: name);
    final boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(outputPath).create(recursive: true);
      await File('$outputPath/$name.png').writeAsBytes(
        bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      image.dispose();
    });
  }

  void device(WidgetTester tester, Size size, double textScale) {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(nativeChannel, (call) async {
      if (call.method == 'launcherIconState') return {'supported': false};
      if (call.method == 'recognizeText') {
        // A pillar sign among the usual garage clutter.
        return [
          for (final (text, top, height) in const [
            ('B2', .34, .12),
            ('C24', .48, .11),
            ('C25', .5, .05),
            ('123가 4567', .7, .06),
            ('출구 EXIT', .08, .04),
            ('제한높이 2.3m', .16, .03),
            ('경차전용', .78, .035),
            ('관리사무소 031-123-4567', .88, .02),
          ])
            {
              'text': text,
              'left': .3,
              'top': top,
              'width': .4,
              'height': height,
            },
        ];
      }
      return null;
    });
    messenger.setMockMethodCallHandler(
      pickerChannel,
      (call) async => call.method == 'pickImage' ? photoPath : null,
    );
    addTearDown(() {
      messenger.setMockMethodCallHandler(nativeChannel, null);
      messenger.setMockMethodCallHandler(pickerChannel, null);
    });
  }

  Widget app(Widget home) => RepaintBoundary(
    key: boundaryKey,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme().copyWith(platform: TargetPlatform.iOS),
      home: home,
    ),
  );

  ParkingRecord record(
    String id, {
    String floor = '',
    String zone = '',
    String spot = '',
    String label = '',
    String note = '',
    String by = 'demo-me',
    required Duration ago,
  }) => ParkingRecord(
    id: id,
    vehicleId: 'demo-car',
    floor: floor,
    zone: zone,
    spot: spot,
    locationLabel: label,
    note: note,
    createdBy: by,
    createdAt: DateTime.now().subtract(ago),
  );

  Future<(AppController, SharedPreferences)> family(
    List<ParkingRecord> records, {
    bool demo = false,
    bool owner = true,
    bool vehicle = true,
  }) async {
    final car = Vehicle(
      id: 'demo-car',
      ownerId: owner ? 'demo-me' : 'mom',
      name: '우리 가족 차',
      plate: '123가 4567',
      apartment: '래미안 3단지',
      latestId: records.isEmpty ? null : records.first.id,
    );
    SharedPreferences.setMockInitialValues({
      DemoParkingRepository.storageKey: jsonEncode({
        'parkingOptionsVersion': 1,
        'profileName': '민수',
        'vehicles': [if (vehicle) car.toJson()],
        'records': [for (final r in records) r.toJson()],
      }),
    });
    final preferences = await SharedPreferences.getInstance();
    final repository = demo
        ? DemoParkingRepository(preferences)
        : _FamilyRepository(preferences, owner: owner);
    await repository.initialize();
    final controller = AppController(repository, preferences: preferences);
    await controller.initialize();
    addTearDown(controller.dispose);
    return (controller, preferences);
  }

  List<ParkingRecord> history() => [
    record('r0', label: 'B2 C24', ago: const Duration(minutes: 42)),
    record('r1', label: '103동 P-27', by: 'mom', ago: const Duration(hours: 20)),
    record(
      'r2',
      floor: 'B1',
      zone: 'A',
      spot: '12',
      by: 'dad',
      ago: const Duration(days: 2, hours: 3),
    ),
    record(
      'r3',
      label: '정문 옆 방문객 주차장',
      note: '엘리베이터 입구 가까이에 있어요.',
      ago: const Duration(days: 4),
    ),
    record(
      'r4',
      floor: 'B3',
      zone: 'D',
      by: 'mom',
      ago: const Duration(days: 6),
    ),
    record('r5', label: 'B2 C24', ago: const Duration(days: 8)),
  ];

  Finder tab(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  const phone = Size(393, 852);
  const small = Size(320, 640);

  Future<void> shell(
    WidgetTester tester,
    List<ParkingRecord> records, {
    Size size = phone,
    double scale = 1,
    bool demo = false,
    bool owner = true,
    bool vehicle = true,
    String? invite,
  }) async {
    device(tester, size, scale);
    final (controller, preferences) = await family(
      records,
      demo: demo,
      owner: owner,
      vehicle: vehicle,
    );
    await tester.pumpWidget(
      app(
        AppShell(
          controller: controller,
          preferences: preferences,
          onLogout: () async {},
          pendingInvite: invite,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void scene(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets('design capture $name', (tester) async {
      final previous = debugDisableShadows;
      debugDisableShadows = false;
      try {
        await body(tester);
      } finally {
        debugDisableShadows = previous;
        debugDefaultTargetPlatformOverride = null;
      }
    }, skip: !capture);
  }

  scene('auth', (tester) async {
    device(tester, phone, 1);
    await tester.pumpWidget(
      app(AuthScreen(client: _SignedOutClient(), onDemo: () async {})),
    );
    // The brand image decodes outside the fake clock.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await save(tester, '01-auth');
  });

  scene('onboarding', (tester) async {
    await shell(tester, [], vehicle: false);
    await save(tester, '02-onboarding');
  });

  scene('onboarding invited', (tester) async {
    await shell(tester, [], vehicle: false, invite: 'ABCD');
    await save(tester, '03-onboarding-invited');
  });

  scene('home empty', (tester) async {
    await shell(tester, []);
    await save(tester, '04-home-empty');
  });

  scene('home label', (tester) async {
    await shell(tester, history());
    await save(tester, '05-home-label');
  });

  scene('home structured', (tester) async {
    await shell(tester, [
      record(
        's0',
        floor: 'B2',
        zone: 'C',
        spot: '24',
        note: '엘리베이터 입구 가까이에 있어요.',
        by: 'mom',
        ago: const Duration(hours: 3),
      ),
    ]);
    await save(tester, '06-home-structured');
  });

  scene('home long label', (tester) async {
    await shell(tester, [
      record(
        'l0',
        label: '롯데백화점 본점 지하 3층 에스컬레이터 옆 기둥 37번',
        by: 'dad',
        ago: const Duration(days: 1, hours: 2),
      ),
    ], demo: true);
    await save(tester, '07-home-long-demo');
  });

  scene('home small large text', (tester) async {
    await shell(tester, history(), size: small, scale: 1.3);
    await save(tester, '08-home-320-large');
  });

  scene('home wide', (tester) async {
    await shell(tester, history(), size: const Size(1180, 820));
    await save(tester, '25-home-wide');
  });

  scene('home text 2x', (tester) async {
    await shell(tester, history(), size: small, scale: 2);
    await save(tester, '26-home-320-2x');
    await tester.ensureVisible(find.text('주차 기록하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('주차 기록하기'));
    await save(tester, '27-form-320-2x');
    await tester.enterText(find.byType(TextField), 'B3 A1');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('주차 기록 저장'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('주차 기록 저장'));
    await save(tester, '31-home-saved-320-2x');
  });

  scene('parking form', (tester) async {
    await shell(tester, history());
    await tester.tap(find.text('주차 기록하기'));
    await save(tester, '09-form-empty');
    await tester.tap(find.text('표지판 촬영'));
    await photoShown(tester);
    await save(tester, '10-form-photo');
    await tester.tap(find.text('층·구역으로 입력'));
    await save(tester, '11-form-structured');
  });

  scene('parking form small', (tester) async {
    await shell(tester, history(), size: small, scale: 1.3);
    await tester.ensureVisible(find.text('주차 기록하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('주차 기록하기'));
    await save(tester, '12-form-320-large');
    await tester.tap(find.text('표지판 촬영'));
    await photoShown(tester);
    await save(tester, '13-form-photo-320-large');
  });

  scene('history', (tester) async {
    await shell(tester, history());
    await tester.tap(tab('주차 이력'));
    await save(tester, '14-history');
    await tester.enterText(find.byType(TextField), '없는 곳');
    await save(tester, '15-history-no-result');
  });

  scene('family', (tester) async {
    await shell(tester, history());
    await tester.tap(tab('우리 가족'));
    await save(tester, '16-family-owner');
    await tester.tap(find.text('가족 초대하기'));
    await tester.pump();
    await save(tester, '17-invite-sheet', settle: false);
  });

  scene('demo guides', (tester) async {
    await shell(tester, history(), demo: true);
    await tester.tap(find.text('주차 기록하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('층·구역으로 입력'));
    await save(tester, '32-form-structured-recent');
    await tester.enterText(find.widgetWithText(TextField, '주차 번호 (선택)'), '9');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('기록 창 닫기'));
    await save(tester, '33-discard');
    await tester.tap(find.text('나가기'));
    await tester.pumpAndSettle();
    await tester.tap(tab('우리 가족'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('가족 초대 안내'));
    await save(tester, '34-demo-invite');
  });

  scene('home demo and widget guide 2x', (tester) async {
    await shell(
      tester,
      history(),
      size: const Size(320, 568),
      scale: 2,
      demo: true,
    );
    await save(tester, '35-home-demo-320x568-2x');
    await tester.ensureVisible(find.text('추가 방법 보기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('추가 방법 보기'));
    await save(tester, '36-widget-guide-320x568-2x');
  });

  scene('auth 2x', (tester) async {
    device(tester, const Size(320, 568), 2);
    await tester.pumpWidget(
      app(
        AuthScreen(
          client: _SignedOutClient(),
          onDemo: () async {},
          hasDemoRecords: true,
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await save(tester, '37-auth-320x568-2x');
  });

  scene('family member', (tester) async {
    await shell(tester, history(), owner: false);
    await tester.tap(tab('우리 가족'));
    await save(tester, '18-family-member');
    await tester.tap(find.text('이 차량에서 나가기'));
    await save(tester, '28-leave-confirm');
  });

  scene('settings', (tester) async {
    await shell(tester, history());
    await tester.tap(tab('설정'));
    await save(tester, '19-settings');
    await tester.drag(
      find.byKey(const ValueKey('app-shell-scroll')),
      const Offset(0, -600),
    );
    await save(tester, '20-settings-bottom');
    await tester.ensureVisible(find.text('홈 화면 위젯'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('홈 화면 위젯'));
    await save(tester, '21-widget-guide');
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('차량 찾기 표시'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('차량 찾기 표시'));
    await save(tester, '22-finding');
  });

  scene('settings small large text', (tester) async {
    await shell(tester, history(), size: small, scale: 1.3);
    await tester.tap(tab('설정'));
    await save(tester, '29-settings-320-large');
  });

  scene('parking form structured small', (tester) async {
    await shell(tester, history(), size: small);
    await tester.tap(find.text('주차 기록하기'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('층·구역으로 입력'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('층·구역으로 입력'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('구역'));
    await save(tester, '30-form-structured-320');
  });

  scene('settings apartment', (tester) async {
    await shell(tester, history());
    await tester.tap(tab('설정'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('래미안 3단지'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('래미안 3단지'));
    await save(tester, '23-apartment');
  });

  scene('register vehicle', (tester) async {
    await shell(tester, [], vehicle: false);
    await tester.tap(find.text('새 차량 등록'));
    await save(tester, '24-register');
  });
}
