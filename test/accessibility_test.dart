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

/// Accessibility guidelines and layout exceptions for every screen, at a
/// regular phone, a small phone with large text and a small phone with 2x text.
/// The screen setup mirrors design_capture_test.dart.
///
/// Every screen is checked at the top and again step by step down to the end of
/// its scrollables. All findings of a test are collected and reported together,
/// so one failing check does not hide the others.
///
/// Two checks differ from the stock guidelines:
///
/// * Tap targets are measured only while nothing clips them, because a row half
///   scrolled out is not a small target. Every tappable node must be measured
///   that way at least once.
/// * Text contrast comes from the resolved text and background colours.
///   textContrastGuideline samples pixels at logical resolution, where thin
///   13px glyphs have too few solid pixels: it reported 1.1:1 to 4.2:1 for text
///   painted in Palette.muted (5.5:1 or better).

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

/// Local storage that reads like a signed-in family.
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

const _nativeChannel = MethodChannel('carcar/native');
const _pickerChannel = MethodChannel('plugins.flutter.io/image_picker');
final _photoPath = '${Directory.systemTemp.path}/carcar-a11y-sign.png';

/// A screen leaves this false when something behind it never stops animating.
class _Settle {
  bool value = true;
}

typedef _Open = Future<void> Function(WidgetTester tester, _Settle settle);

void _device(WidgetTester tester, Size size, double textScale) {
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
  messenger.setMockMethodCallHandler(_nativeChannel, (call) async {
    if (call.method == 'launcherIconState') return {'supported': false};
    if (call.method == 'recognizeText') {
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
          {'text': text, 'left': .3, 'top': top, 'width': .4, 'height': height},
      ];
    }
    return null;
  });
  messenger.setMockMethodCallHandler(
    _pickerChannel,
    (call) async => call.method == 'pickImage' ? _photoPath : null,
  );
  addTearDown(() {
    messenger.setMockMethodCallHandler(_nativeChannel, null);
    messenger.setMockMethodCallHandler(_pickerChannel, null);
  });
}

Widget _app(Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: buildTheme().copyWith(platform: TargetPlatform.iOS),
  home: home,
);

ParkingRecord _record(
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

List<ParkingRecord> _history() => [
  _record('r0', label: 'B2 C24', ago: const Duration(minutes: 42)),
  _record('r1', label: '103동 P-27', by: 'mom', ago: const Duration(hours: 20)),
  _record(
    'r2',
    floor: 'B1',
    zone: 'A',
    spot: '12',
    by: 'dad',
    ago: const Duration(days: 2, hours: 3),
  ),
  _record(
    'r3',
    label: '정문 옆 방문객 주차장',
    note: '엘리베이터 입구 가까이에 있어요.',
    ago: const Duration(days: 4),
  ),
  _record(
    'r4',
    floor: 'B3',
    zone: 'D',
    by: 'mom',
    ago: const Duration(days: 6),
  ),
  _record('r5', label: 'B2 C24', ago: const Duration(days: 8)),
];

Future<void> _shell(
  WidgetTester tester,
  List<ParkingRecord> records, {
  bool demo = false,
  bool owner = true,
  bool vehicle = true,
  String? invite,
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
  await tester.pumpWidget(
    _app(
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

/// Brings [finder] to the middle of its viewport, building lazy content on the
/// way, so that large text does not leave the target under the navigation bar.
Future<void> _reveal(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await Scrollable.ensureVisible(
    finder.evaluate().first,
    alignment: .5,
    duration: Duration.zero,
  );
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await _reveal(tester, finder);
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

/// Lets the photo's bytes and its decoding finish outside the fake clock.
Future<void> _photoShown(WidgetTester tester) async {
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
}

Future<void> _openForm(WidgetTester tester) async {
  await _shell(tester, _history());
  await _tapText(tester, '주차 기록하기');
  expect(find.text('표지판 촬영'), findsOneWidget, reason: 'form not open');
}

Future<void> _openPhotoForm(WidgetTester tester) async {
  await _openForm(tester);
  await _tapText(tester, '표지판 촬영');
  await _photoShown(tester);
  // The preview may sit outside the built part of a short screen.
  expect(find.text('층·구역으로 입력'), findsOneWidget, reason: 'form lost');
}

final Map<String, _Open> _screens = {
  'auth': (tester, settle) async {
    await tester.pumpWidget(
      _app(AuthScreen(client: _SignedOutClient(), onDemo: () async {})),
    );
    // The brand image decodes outside the fake clock.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
  },
  'onboarding': (tester, settle) => _shell(tester, [], vehicle: false),
  'onboarding invited': (tester, settle) =>
      _shell(tester, [], vehicle: false, invite: 'ABCD'),
  'home empty': (tester, settle) => _shell(tester, []),
  'home label': (tester, settle) => _shell(tester, _history()),
  'home structured': (tester, settle) => _shell(tester, [
    _record(
      's0',
      floor: 'B2',
      zone: 'C',
      spot: '24',
      note: '엘리베이터 입구 가까이에 있어요.',
      by: 'mom',
      ago: const Duration(hours: 3),
    ),
  ]),
  'home long label demo': (tester, settle) => _shell(tester, [
    _record(
      'l0',
      label: '롯데백화점 본점 지하 3층 에스컬레이터 옆 기둥 37번',
      by: 'dad',
      ago: const Duration(days: 1, hours: 2),
    ),
  ], demo: true),
  'parking form empty': (tester, settle) => _openForm(tester),
  'parking form after photo': (tester, settle) => _openPhotoForm(tester),
  'parking form structured': (tester, settle) async {
    await _openPhotoForm(tester);
    await _tapText(tester, '층·구역으로 입력');
    expect(find.text('위치 한 줄로 입력'), findsOneWidget);
  },
  'history': (tester, settle) async {
    await _shell(tester, _history());
    await _tab(tester, '주차 이력');
    expect(find.byType(TextField), findsOneWidget);
  },
  'history no result': (tester, settle) async {
    await _shell(tester, _history());
    await _tab(tester, '주차 이력');
    await _reveal(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), '없는 곳');
    await tester.pumpAndSettle();
  },
  'family owner': (tester, settle) async {
    await _shell(tester, _history());
    await _tab(tester, '우리 가족');
  },
  'invite sheet': (tester, settle) async {
    await _shell(tester, _history());
    await _tab(tester, '우리 가족');
    await _reveal(tester, find.text('가족 초대하기'));
    await tester.tap(find.text('가족 초대하기'));
    // The button keeps spinning behind the open sheet and never settles.
    settle.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('초대 링크 공유'), findsOneWidget, reason: 'no sheet');
  },
  'family member': (tester, settle) async {
    await _shell(tester, _history(), owner: false);
    await _tab(tester, '우리 가족');
  },
  'settings': (tester, settle) async {
    await _shell(tester, _history());
    await _tab(tester, '설정');
  },
  'widget guide': (tester, settle) async {
    await _shell(tester, _history());
    await _tab(tester, '설정');
    await _tapText(tester, '홈 화면 위젯');
    expect(find.text('닫기'), findsOneWidget, reason: 'guide not open');
  },
  'finding view': (tester, settle) async {
    await _shell(tester, _history());
    await _tab(tester, '설정');
    await _tapText(tester, '차량 찾기 표시');
    // The duration choices exist only in the finding sheet.
    expect(find.byType(ChoiceChip), findsWidgets, reason: 'view not open');
  },
  'apartment setup': (tester, settle) async {
    await _shell(tester, _history());
    await _tab(tester, '설정');
    await _tapText(tester, '래미안 3단지');
    expect(find.text('우리 주차장 설정'), findsOneWidget, reason: 'not open');
  },
  'vehicle registration': (tester, settle) async {
    await _shell(tester, [], vehicle: false);
    await _tapText(tester, '새 차량 등록');
    expect(find.byType(TextField), findsWidgets, reason: 'form not open');
  },
};

/// Whether nothing on screen clips [object]: it is inside the view and inside
/// every scroll viewport above it, which also keeps it clear of pinned headers
/// and footers. Along an axis where it is larger than a viewport it can never
/// be inside, so filling that viewport counts.
bool _unclipped(WidgetTester tester, RenderObject object) {
  Rect global(RenderObject target, Rect rect) =>
      MatrixUtils.transformRect(target.getTransformTo(null), rect);
  bool within(double start, double end, double from, double to) =>
      start >= from - .5 && end <= to + .5;

  final bounds = global(object, object.semanticBounds);
  final view = tester.view;
  final screen = view.physicalSize / view.devicePixelRatio;
  if (!within(bounds.left, bounds.right, 0, screen.width) ||
      !within(bounds.top, bounds.bottom, 0, screen.height)) {
    // Only something that also fills a viewport may reach past the screen.
    if (bounds.height <= screen.height && bounds.width <= screen.width) {
      return false;
    }
  }
  for (var up = object.parent; up != null; up = up.parent) {
    if (up is! RenderAbstractViewport) continue;
    final port = global(up, up.paintBounds);
    final across =
        within(bounds.left, bounds.right, port.left, port.right) ||
        within(port.left, port.right, bounds.left, bounds.right);
    final down =
        within(bounds.top, bounds.bottom, port.top, port.bottom) ||
        within(port.top, port.bottom, bounds.top, bounds.bottom);
    if (!across || !down) return false;
  }
  return true;
}

/// Tap target sizes, gathered over every scroll position of one screen.
class _TapTargets {
  final _pending = <int, (String, RenderObject?)>{};
  final _measured = <int>{};

  void measure(WidgetTester tester, List<String> findings) {
    final objects = <int, RenderObject>{};
    void index(RenderObject object) {
      final node = object.debugSemantics;
      if (node != null) objects[node.id] = object;
      object.visitChildren(index);
    }

    index(tester.binding.renderViews.first);

    void visit(SemanticsNode node) {
      node.visitChildren((child) {
        visit(child);
        return true;
      });
      // The stock rule decides what counts as a tap target.
      const stock = androidTapTargetGuideline as MinimumTapTargetGuideline;
      if (node.isMergedIntoParent || stock.shouldSkipNode(node)) return;
      final data = node.getSemanticsData();
      final name = '"${data.label.isEmpty ? data.tooltip : data.label}"';
      final object = objects[node.id];
      if (object == null || !_unclipped(tester, object)) {
        if (!_measured.contains(node.id)) _pending[node.id] = (name, object);
        return;
      }
      _measured.add(node.id);
      _pending.remove(node.id);
      var rect = node.rect;
      for (SemanticsNode? up = node; up != null; up = up.parent) {
        final transform = up.transform;
        if (transform != null) {
          rect = MatrixUtils.transformRect(transform, rect);
        }
      }
      final size = rect.size / tester.view.devicePixelRatio;
      for (final (platform, minimum) in const [('Android', 48), ('iOS', 44)]) {
        if (size.width < minimum - .001 || size.height < minimum - .001) {
          findings.add(
            '$platform tap target $name is '
            '${size.width.toStringAsFixed(1)}x'
            '${size.height.toStringAsFixed(1)}, needs ${minimum}x$minimum',
          );
        }
      }
    }

    visit(
      tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!,
    );
  }

  /// Gives targets taller than a scroll step one more chance, then reports any
  /// that were never seen whole.
  Future<void> finish(
    WidgetTester tester,
    _Settle settle,
    List<String> findings,
  ) async {
    for (final (_, object) in _pending.values.toList()) {
      if (object == null || !object.attached) continue;
      object.showOnScreen();
      await _advance(tester, settle);
      measure(tester, findings);
    }
    for (final (name, _) in _pending.values) {
      findings.add('tap target $name was never fully visible, so not measured');
    }
  }
}

double _luminanceRatio(Color a, Color b) {
  final first = a.computeLuminance() + .05;
  final second = b.computeLuminance() + .05;
  return first > second ? first / second : second / first;
}

String _hex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// WCAG exempts the text of controls that cannot be used.
bool _isDisabled(Widget widget) => switch (widget) {
  ButtonStyleButton() => !widget.enabled,
  IconButton() => widget.onPressed == null,
  ChoiceChip() => widget.onSelected == null,
  ListTile() => !widget.enabled,
  Semantics() => widget.properties.enabled == false,
  _ => false,
};

/// [color] as it ends up on screen behind [element]: the text and the fills
/// below it are composited up the tree until the background is opaque. Returns
/// the reason instead when that cannot be decided from the widgets.
({Color? text, Color? background, String? problem}) _onScreen(
  Element element,
  Color color,
) {
  var text = color;
  var background = const Color(0x00000000);
  String? problem;

  void fill(Color? under) {
    if (under == null || background.a >= .999) return;
    text = Color.alphaBlend(text, under);
    background = Color.alphaBlend(background, under);
  }

  void decoration(Decoration? value) {
    if (background.a >= .999) return;
    if (value is BoxDecoration) {
      if (value.gradient != null || value.image != null) {
        problem ??= 'gradient or image decoration';
      }
      fill(value.color);
    } else if (value is ShapeDecoration) {
      if (value.gradient != null || value.image != null) {
        problem ??= 'gradient or image decoration';
      }
      fill(value.color);
    } else if (value != null) {
      problem ??= 'decoration ${value.runtimeType}';
    }
  }

  bool holdsImage(Element stack) {
    var found = false;
    void look(Element child) {
      found = found || child.widget is Image;
      if (!found) child.visitChildren(look);
    }

    stack.visitChildren(look);
    return found;
  }

  void visit(Element ancestor) {
    switch (ancestor.widget) {
      case ColoredBox(:final color):
        fill(color);
      case DecoratedBox(decoration: final value, :final position)
          when position == DecorationPosition.background:
        decoration(value);
      case Ink(decoration: final value):
        decoration(value);
      case PhysicalModel(:final color):
        fill(color);
      case PhysicalShape(:final color):
        fill(color);
      case InputDecorator(decoration: final field):
        final theme = Theme.of(ancestor).inputDecorationTheme;
        if (field.filled ?? theme.filled) {
          fill(field.fillColor ?? theme.fillColor);
        }
      // Material draws the outline of a shape with a painter; it is no fill.
      case CustomPaint(:final painter?)
          when background.a < .999 &&
              '${painter.runtimeType}' != '_ShapeBorderPainter':
        problem ??= 'painted background ${painter.runtimeType}';
      case Stack() when background.a < .999 && holdsImage(ancestor):
        problem ??= 'drawn over an image';
      // Opacity fades the text and the fills inside it together.
      case Opacity(:final opacity):
        text = text.withValues(alpha: text.a * opacity);
        background = background.withValues(alpha: background.a * opacity);
      case FadeTransition(:final opacity):
        text = text.withValues(alpha: text.a * opacity.value);
        background = background.withValues(alpha: background.a * opacity.value);
      default:
        break;
    }
  }

  visit(element);
  element.visitAncestorElements((ancestor) {
    visit(ancestor);
    return true;
  });
  if (background.a < .999) problem ??= 'no opaque background';
  return problem == null
      ? (text: text, background: background, problem: null)
      : (text: null, background: null, problem: problem);
}

/// The runs of text in [span], each with its effective style.
Iterable<(String, TextStyle)> _runs(InlineSpan span, TextStyle style) sync* {
  if (span is! TextSpan) return;
  final own = style.merge(span.style);
  if (span.text case final text?) yield (text, own);
  for (final child in span.children ?? const <InlineSpan>[]) {
    yield* _runs(child, own);
  }
}

/// Requires 4.5:1 for every built text, or 3:1 for large text. Icons are not
/// text and are left out, as are disabled controls and routes under a dialog.
void _checkContrast(List<String> findings) {
  var checked = 0;
  final texts = find.byWidgetPredicate(
    (widget) => widget is RichText || widget is EditableText,
  );
  for (final element in texts.evaluate()) {
    if (ModalRoute.of(element)?.isCurrent == false) continue;
    var disabled = false;
    var hidden = false;
    element.visitAncestorElements((ancestor) {
      final widget = ancestor.widget;
      disabled = disabled || _isDisabled(widget);
      hidden =
          hidden ||
          (widget is Opacity && widget.opacity == 0) ||
          (widget is FadeTransition && widget.opacity.value == 0);
      return true;
    });
    if (disabled || hidden) continue;

    final widget = element.widget;
    final List<(String, TextStyle)> runs;
    final TextScaler scaler;
    if (widget is RichText) {
      runs = _runs(widget.text, const TextStyle()).toList();
      scaler = widget.textScaler;
    } else {
      final field = widget as EditableText;
      runs = [(field.controller.text, field.style)];
      scaler = field.textScaler ?? MediaQuery.textScalerOf(element);
    }
    for (final (text, style) in runs) {
      if (text.trim().isEmpty) continue;
      if (style.fontFamily?.endsWith('Icons') ?? false) continue;
      final shown = '"${text.replaceAll('\u2060', '')}"';
      final color = style.foreground == null ? style.color : null;
      if (color == null) {
        findings.add('contrast unresolved, no plain text colour: $shown');
        continue;
      }
      checked++;
      final result = _onScreen(element, color);
      if (result.problem != null) {
        findings.add('contrast unresolved, ${result.problem}: $shown');
        continue;
      }
      final size = scaler.scale(style.fontSize ?? 14);
      final bold =
          (style.fontWeight ?? FontWeight.w400).value >= FontWeight.w700.value;
      final required = size >= 24 || (bold && size >= 18.66) ? 3.0 : 4.5;
      final ratio = _luminanceRatio(result.text!, result.background!);
      if (ratio < required) {
        findings.add(
          'contrast ${ratio.toStringAsFixed(2)}:1, needs $required:1, '
          '${_hex(result.text!)} on ${_hex(result.background!)}: $shown',
        );
      }
    }
  }
  if (checked == 0) findings.add('contrast checked no text at all');
}

/// Runs every check at the current scroll position and records each failure.
Future<void> _check(
  WidgetTester tester,
  _TapTargets targets,
  List<String> findings,
) async {
  final exception = tester.takeException();
  if (exception != null) findings.add('exception: $exception');
  targets.measure(tester, findings);
  _checkContrast(findings);
  try {
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  } on TestFailure catch (failure) {
    findings.add('labeledTapTarget: ${failure.message}');
  }
}

Future<void> _advance(WidgetTester tester, _Settle settle) async {
  if (settle.value) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Returns every scrollable to its start, because opening a screen may have
/// scrolled to reach a button.
Future<void> _scrollToTop(WidgetTester tester, _Settle settle) async {
  for (final element in find.byType(Scrollable).evaluate().toList()) {
    final state = (element as StatefulElement).state as ScrollableState;
    if (state.position.hasContentDimensions) {
      state.position.jumpTo(state.position.minScrollExtent);
    }
  }
  await _advance(tester, settle);
}

/// Moves every scrollable down by part of a page. Returns false once all of
/// them are at their end.
Future<bool> _scrollPage(WidgetTester tester, _Settle settle) async {
  var moved = false;
  final count = find.byType(Scrollable).evaluate().length;
  for (var index = 0; index < count; index++) {
    final scrollables = find.byType(Scrollable);
    if (index >= scrollables.evaluate().length) break;
    final position = tester
        .state<ScrollableState>(scrollables.at(index))
        .position;
    if (!position.hasContentDimensions) continue;
    if (position.pixels >= position.maxScrollExtent - 1) continue;
    position.jumpTo(
      (position.pixels + position.viewportDimension * .4).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
    );
    moved = true;
  }
  await _advance(tester, settle);
  return moved;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // Real fonts: the test font would distort both layout and contrast.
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
      const Rect.fromLTWH(170, 250, 260, 250),
      Paint()..color = const Color(0xFF1F56C8),
    );
    final image = await recorder.endRecording().toImage(600, 800);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(_photoPath).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });

  group('the checks themselves', () {
    Future<List<String>> contrast(WidgetTester tester, Widget child) async {
      await tester.pumpWidget(
        _app(
          Material(
            color: Colors.white,
            child: Center(child: child),
          ),
        ),
      );
      final findings = <String>[];
      _checkContrast(findings);
      return findings;
    }

    testWidgets('report a pale text colour', (tester) async {
      final findings = await contrast(
        tester,
        const Text('pale', style: TextStyle(color: Color(0xFF999999))),
      );
      expect(findings.single, startsWith('contrast 2.85:1'));
    });

    testWidgets('report text faded by opacity', (tester) async {
      final findings = await contrast(
        tester,
        const Opacity(
          opacity: .3,
          child: Text('faded', style: TextStyle(color: Colors.black)),
        ),
      );
      expect(findings.single, startsWith('contrast 2.'));
    });

    testWidgets('report a small target but not a clipped one', (tester) async {
      final semantics = tester.ensureSemantics();
      Widget button(String label, double size) => Semantics(
        container: true,
        button: true,
        label: label,
        onTap: () {},
        child: SizedBox.square(dimension: size),
      );
      await tester.pumpWidget(
        _app(
          Center(
            child: SizedBox(
              width: 200,
              height: 100,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    button('small', 40),
                    const SizedBox(height: 40),
                    button('halfway', 60),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final targets = _TapTargets();
      final findings = <String>[];
      targets.measure(tester, findings);
      expect(findings, hasLength(2), reason: '$findings');
      expect(findings, everyElement(contains('"small"')));
      await targets.finish(tester, _Settle(), findings);
      expect(findings, hasLength(2), reason: '$findings');
      semantics.dispose();
    });

    testWidgets('report a target that is never whole', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.centerLeft,
            child: Transform.translate(
              offset: const Offset(-30, 0),
              child: Semantics(
                container: true,
                label: 'cut off',
                onTap: () {},
                child: const SizedBox.square(dimension: 60),
              ),
            ),
          ),
        ),
      );
      final targets = _TapTargets();
      final findings = <String>[];
      targets.measure(tester, findings);
      await targets.finish(tester, _Settle(), findings);
      expect(findings.single, contains('never fully visible'));
      semantics.dispose();
    });
  });

  const variants = [
    (Size(393, 852), 1.0),
    (Size(320, 568), 1.3),
    (Size(320, 568), 2.0),
  ];

  for (final MapEntry(key: name, value: open) in _screens.entries) {
    for (final (size, scale) in variants) {
      final title =
          '$name at ${size.width.toInt()}x${size.height.toInt()} '
          'text ${scale}x';
      testWidgets(title, (tester) async {
        final shadows = debugDisableShadows;
        debugDisableShadows = false;
        final semantics = tester.ensureSemantics();
        // A set: the same failure shows up at several scroll positions.
        final findings = <String>{};
        final errors = <String>[];
        // Keep the full report of each framework error: takeException() alone
        // drops the widget and source line that caused an overflow.
        final report = FlutterError.onError;
        FlutterError.onError = (details) {
          errors.add('framework error: $details');
          report?.call(details);
        };
        try {
          _device(tester, size, scale);
          final settle = _Settle();
          await open(tester, settle);
          await _scrollToTop(tester, settle);
          final targets = _TapTargets();
          final found = <String>[];
          await _check(tester, targets, found);
          for (var step = 1; step <= 60; step++) {
            if (!await _scrollPage(tester, settle)) break;
            await _check(tester, targets, found);
          }
          await targets.finish(tester, settle, found);
          findings.addAll(found);
        } finally {
          FlutterError.onError = report;
          semantics.dispose();
          debugDisableShadows = shadows;
          debugDefaultTargetPlatformOverride = null;
        }
        findings.addAll(errors);
        expect(
          findings,
          isEmpty,
          reason: '$title\n${findings.join('\n---\n')}',
        );
      });
    }
  }
}
