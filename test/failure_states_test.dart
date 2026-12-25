import 'dart:async';
import 'dart:convert';

import 'package:carcar/app/theme.dart';
import 'package:carcar/core/app_controller.dart';
import 'package:carcar/core/models.dart';
import 'package:carcar/core/native_bridge.dart';
import 'package:carcar/core/repository.dart';
import 'package:carcar/features/auth_screen.dart';
import 'package:carcar/features/management.dart';
import 'package:carcar/features/shell.dart';
import 'package:carcar/main.dart';
import 'package:carcar/shared/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'session_test.dart' show SessionRepository, TestAuth, TestClient;

const _native = MethodChannel('carcar/native');
const _generic = '연결이 불안정해요. 다시 시도해 주세요.';
const _slow = '응답이 늦어지고 있어요. 연결을 확인하고 다시 시도해 주세요.';
const _expired = '로그인이 만료됐어요. 다시 로그인해 주세요. 저장 중이던 위치가 있다면 다시 기록해 주세요.';
const _shareEnded = '이 차량의 공유가 끝났어요. 다시 보려면 가족에게 새 초대를 받아 주세요.';
const _loadFailed = '주차 위치를 불러오지 못했어요';

/// A server this test can take offline, stall or change behind the app.
class _Server implements ParkingRepository {
  _Server({this.owner = true, this.hasCar = true, int recordCount = 1})
    : history = [
        for (var i = 0; i < recordCount; i++)
          ParkingRecord(
            id: 'r$i',
            vehicleId: 'car',
            locationLabel: 'B2 C24',
            spot: '',
            note: '',
            createdBy: 'me',
            createdAt: DateTime(2026, 12, 1).subtract(Duration(hours: i)),
          ),
      ];
  final bool owner;
  bool hasCar;
  Object? loadFailure;

  /// Every change waits for this answer once it is set.
  Completer<void>? stall;
  Completer<void>? loadStall;
  final List<ParkingRecord> history;
  late List<FamilyMember> family = [
    FamilyMember(id: 'me', name: '엄마', owner: owner),
    FamilyMember(id: 'other', name: '민수', owner: !owner),
  ];
  @override
  bool get isDemo => false;
  @override
  String get userId => 'me';
  @override
  String? get accountName => null;
  @override
  Map<String, dynamic>? widgetSession(Vehicle vehicle) => null;
  @override
  Future<List<Vehicle>> vehicles() async {
    await loadStall?.future;
    if (loadFailure != null) throw loadFailure!;
    return [
      if (hasCar)
        Vehicle(
          id: 'car',
          ownerId: owner ? 'me' : 'other',
          name: '우리 차',
          plate: '12가 3456',
          apartment: '집',
          latestId: history.firstOrNull?.id,
        ),
    ];
  }

  @override
  Future<List<ParkingRecord>> records(String vehicleId) async =>
      List.of(history);
  @override
  Future<List<FamilyMember>> members(String vehicleId) async => List.of(family);
  @override
  Future<String> profileName() async => '엄마';
  @override
  Future<void> updateProfileName(String name) async => stall?.future;
  @override
  Future<String> createVehicle(String a, String p, String n, String m) async {
    await stall?.future;
    hasCar = true;
    return 'car';
  }

  @override
  Future<String> join(String code) async {
    await stall?.future;
    hasCar = true;
    return 'car';
  }

  @override
  Future<Map<String, dynamic>> invite(String vehicleId) async {
    await stall?.future;
    return {'code': 'a' * 48, 'expires_at': '2026-12-25T03:00:00Z'};
  }

  @override
  Future<void> removeMember(String vehicleId, String userId) async {
    await stall?.future;
    family = family.where((m) => m.id != userId).toList();
  }

  @override
  Future<void> leave(String vehicleId) async {
    await stall?.future;
    hasCar = false;
  }

  @override
  Future<void> updateApartment(
    String vehicleId,
    String name,
    List<String> floors,
    List<String> zones,
  ) async => stall?.future;
  @override
  void watch(void Function() onChange) {}
  @override
  Future<void> dispose() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The server names a joiner '가족' until the app sends the account name.
class _JoinServer extends _Server {
  _JoinServer() : super(owner: false, hasCar: false);
  String name = '가족';
  @override
  String? get accountName => '지수';
  @override
  Future<String> profileName() async => name;
  @override
  Future<void> updateProfileName(String value) async => name = value;
}

/// Like the server client: a confirmed deletion ends the session itself.
class _DeletingRepository extends SessionRepository {
  _DeletingRepository(super.userId, this.auth);
  final TestAuth auth;
  Completer<void>? stall;
  Object? failure;
  @override
  Future<void> deleteAccount({
    Future<AppleCredential?> Function()? reauthenticateApple,
    Future<bool> Function(AppleDisconnectFailure failure)?
    confirmManualAppleDisconnect,
  }) async {
    await stall?.future;
    if (failure != null) throw failure!;
    await auth.signOut();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    messenger.setMockMethodCallHandler(_native, (_) async => null);
  });
  tearDown(() => messenger.setMockMethodCallHandler(_native, null));

  Future<AppController> shell(
    WidgetTester tester,
    ParkingRepository server, {
    Future<void> Function()? onLogout,
    bool settle = true,
    ValueNotifier<String?>? invite,
  }) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final preferences = await SharedPreferences.getInstance();
    final controller = AppController(server, preferences: preferences);
    addTearDown(controller.dispose);
    final load = controller.initialize();
    if (settle) await load;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: ValueListenableBuilder<String?>(
          valueListenable: invite ?? ValueNotifier(null),
          builder: (context, code, _) => AppShell(
            controller: controller,
            preferences: preferences,
            onLogout: onLogout ?? () async {},
            pendingInvite: code,
            onClearInvite: () async => invite?.value = null,
          ),
        ),
      ),
    );
    settle ? await tester.pumpAndSettle() : await tester.pump();
    return controller;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.last);
    await tester.pump();
    await tester.tap(finder.last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> tab(WidgetTester tester, String label) => tap(
    tester,
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );

  group('session end', () {
    Future<TestAuth> app(WidgetTester tester, {String? user}) async {
      final auth = TestAuth();
      if (user != null) auth.signInAs(user);
      await tester.pumpWidget(
        CarcarApp(
          preferences: await SharedPreferences.getInstance(),
          client: TestClient(auth),
          repositoryFactory: (c) => SessionRepository(c.auth.currentUser!.id),
        ),
      );
      await tester.pumpAndSettle();
      return auth;
    }

    void expire(TestAuth auth) {
      auth.session = null;
      auth.lastEvent = AuthChangeEvent.signedOut;
      auth.events.add(
        const AuthState(
          AuthChangeEvent.signedOut,
          null,
          signOutReason: SignOutReason.sessionExpired,
        ),
      );
    }

    testWidgets('by expiry is explained until the next sign-in', (
      tester,
    ) async {
      final auth = await app(tester, user: 'A');
      expect(find.text('A 전용 차량'), findsOneWidget);
      expire(auth);
      await tester.pumpAndSettle();
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(find.text(_expired), findsOneWidget);
      auth.signInAs('A');
      await tester.pumpAndSettle();
      expect(find.text('A 전용 차량'), findsOneWidget);
      await auth.signOut();
      await tester.pumpAndSettle();
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(find.text(_expired), findsNothing);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    });

    testWidgets('found while the app is starting is explained too', (
      tester,
    ) async {
      final auth = await app(tester);
      expect(find.text(_expired), findsNothing);
      expire(auth);
      await tester.pumpAndSettle();
      expect(find.text(_expired), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    });
  });

  group('kept location', () {
    const checking = '저장된 위치예요. 최신 위치를 확인하고 있어요.';
    Future<SharedPreferences> seen({bool withTime = true}) async {
      final preferences = await SharedPreferences.getInstance();
      final before = AppController(_Server(), preferences: preferences);
      await before.initialize();
      before.dispose();
      final copy =
          jsonDecode(preferences.getString(AppController.lastSeenKey)!)
              as Map<String, dynamic>;
      if (withTime) {
        copy['syncedAt'] = DateTime(2026, 3, 4, 18, 40).toIso8601String();
      } else {
        copy.remove('syncedAt');
      }
      await preferences.setString(AppController.lastSeenKey, jsonEncode(copy));
      return preferences;
    }

    for (final withTime in [true, false]) {
      testWidgets('is never shown as current (time known: $withTime)', (
        tester,
      ) async {
        await seen(withTime: withTime);
        final server = _Server()..loadStall = Completer<void>();
        final controller = await shell(tester, server, settle: false);
        expect(find.text('B2 C24'), findsOneWidget);
        expect(find.text(checking), findsOneWidget);
        server.loadFailure = StateError('offline');
        server.loadStall!.complete();
        await tester.pumpAndSettle();
        expect(find.text(checking), findsNothing);
        expect(
          find.text(
            withTime
                ? '최신 위치를 확인하지 못했어요. ${formatDate(DateTime(2026, 3, 4, 18, 40))}에 확인한 위치예요.'
                : '최신 위치를 확인하지 못했어요. 이전에 확인한 위치예요.',
          ),
          findsOneWidget,
        );
        server
          ..loadFailure = null
          ..loadStall = null;
        await controller.refresh();
        await tester.pumpAndSettle();
        expect(find.byType(StatusNotice), findsNothing);
      });
    }

    test('stores when the server last confirmed it', () async {
      final preferences = await SharedPreferences.getInstance();
      final controller = AppController(_Server(), preferences: preferences);
      addTearDown(controller.dispose);
      await controller.initialize();
      final copy = jsonDecode(
        preferences.getString(AppController.lastSeenKey)!,
      );
      expect(
        DateTime.parse(copy['syncedAt'] as String),
        controller.lastSynced!.toUtc(),
      );
    });

    testWidgets('an unreadable time does not lose the location', (
      tester,
    ) async {
      final preferences = await seen();
      final copy =
          jsonDecode(preferences.getString(AppController.lastSeenKey)!) as Map;
      copy['syncedAt'] = 12;
      await preferences.setString(AppController.lastSeenKey, jsonEncode(copy));
      await shell(tester, _Server()..loadFailure = StateError('offline'));
      expect(find.text('B2 C24'), findsOneWidget);
      expect(find.textContaining('이전에 확인한 위치예요.'), findsOneWidget);
    });

    testWidgets('a failed refresh names the time and a known cause', (
      tester,
    ) async {
      final server = _Server();
      final controller = await shell(tester, server);
      server.loadFailure = const PostgrestException(message: '', code: '503');
      await controller.refresh();
      await tester.pumpAndSettle();
      expect(
        find.text(
          '최신 위치를 확인하지 못했어요. ${formatDate(controller.lastSynced!)}에 확인한 위치예요. '
          '서버에 문제가 생겼어요. 잠시 후 다시 시도해 주세요.',
        ),
        findsOneWidget,
      );
    });
  });

  test('knowable causes are not called a bad connection', () {
    String postgrest(String code, [String message = '']) =>
        friendlyError(PostgrestException(message: message, code: code));
    expect(postgrest('PGRST303', 'JWT expired'), '로그인이 만료됐어요. 다시 로그인해 주세요.');
    for (final code in ['500', '502', '503', 'PGRST002', '57014', 'XX000']) {
      expect(postgrest(code), '서버에 문제가 생겼어요. 잠시 후 다시 시도해 주세요.', reason: code);
    }
    for (final code in ['400', '404', 'PGRST116', '23505', '50000']) {
      expect(postgrest(code), _generic, reason: code);
    }
    expect(
      friendlyError(PlatformException(code: 'apple_sign_in_failed')),
      'Apple 로그인을 완료하지 못했어요. 다시 시도해 주세요.',
    );
    expect(friendlyError(PlatformException(code: 'failed')), _generic);
    expect(friendlyError(TimeoutException('')), _generic);
  });

  testWidgets('status notices are announced when they appear', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatusNotice('연결을 확인해 주세요.', error: true, onRetry: () {}),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.text('연결을 확인해 주세요.')),
      isSemantics(label: '연결을 확인해 주세요.', isLiveRegion: true),
    );
    expect(find.byTooltip('다시 시도'), findsOneWidget);
    semantics.dispose();
  });

  group('a change without an answer frees the screen', () {
    VoidCallback? close(WidgetTester tester) => tester
        .widget<RoundCloseButton>(find.byType(RoundCloseButton))
        .onPressed;

    Future<void> giveUp(WidgetTester tester) async {
      if (find.byType(RoundCloseButton).evaluate().isNotEmpty) {
        expect(close(tester), isNull);
      }
      await tester.pump(const Duration(seconds: 16));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(_slow), findsOneWidget);
      if (find.byType(RoundCloseButton).evaluate().isNotEmpty) {
        expect(close(tester), isNotNull);
      }
    }

    testWidgets('registration', (tester) async {
      await shell(tester, _Server(hasCar: false)..stall = Completer());
      await tap(tester, find.text('새 차량 등록'));
      await tester.enterText(find.byType(TextFormField).at(0), '12가 3456');
      await tester.enterText(find.byType(TextFormField).at(2), '엄마');
      await tap(tester, find.text('차량 등록하기'));
      await giveUp(tester);
    });
    testWidgets('join', (tester) async {
      await shell(tester, _Server(hasCar: false)..stall = Completer());
      await tap(tester, find.text('받은 초대로 참여'));
      await tester.enterText(find.byType(TextFormField), 'a' * 48);
      await tap(tester, find.text('가족 차량에 참여하기'));
      await giveUp(tester);
    });
    testWidgets('invitation', (tester) async {
      await shell(tester, _Server()..stall = Completer());
      await tab(tester, '우리 가족');
      await tap(tester, find.text('가족 초대하기'));
      await giveUp(tester);
      expect(find.text('가족 초대하기'), findsOneWidget);
    });
    testWidgets('member removal', (tester) async {
      await shell(tester, _Server()..stall = Completer());
      await tab(tester, '우리 가족');
      await tap(tester, find.byTooltip('민수 구성원 제거'));
      await tap(tester, find.text('공유 해제'));
      await giveUp(tester);
      // Not confirmed, so the member stays listed.
      expect(find.text('민수'), findsOneWidget);
    });
    testWidgets('leaving', (tester) async {
      await shell(tester, _Server(owner: false)..stall = Completer());
      await tab(tester, '우리 가족');
      await tap(tester, find.text('이 차량에서 나가기'));
      await tap(tester, find.text('나가기'));
      await giveUp(tester);
      expect(find.text('이 차량에서 나가기'), findsOneWidget);
    });
    testWidgets('apartment', (tester) async {
      await shell(tester, _Server()..stall = Completer());
      await tab(tester, '설정');
      await tap(tester, find.text('집'));
      await tap(tester, find.text('설정 저장'));
      await giveUp(tester);
    });
    testWidgets('my name', (tester) async {
      await shell(tester, _Server()..stall = Completer());
      await tab(tester, '설정');
      await tap(tester, find.text('내 이름'));
      await tap(tester, find.text('이름 저장'));
      await giveUp(tester);
    });
  });

  group('connected, but the reload fails', () {
    for (final joining in [false, true]) {
      testWidgets(joining ? 'after joining' : 'after registering', (
        tester,
      ) async {
        final server = _Server(hasCar: false);
        await shell(tester, server);
        await tap(tester, find.text(joining ? '받은 초대로 참여' : '새 차량 등록'));
        if (joining) {
          await tester.enterText(find.byType(TextFormField), 'a' * 48);
        } else {
          await tester.enterText(find.byType(TextFormField).at(0), '12가 3456');
          await tester.enterText(find.byType(TextFormField).at(2), '엄마');
        }
        server.loadFailure = StateError('offline');
        await tap(tester, find.text(joining ? '가족 차량에 참여하기' : '차량 등록하기'));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        expect(find.text(_loadFailed), findsOneWidget);
        expect(find.text('새 차량 등록'), findsNothing);
        server.loadFailure = null;
        await tester.tap(find.text('다시 시도'));
        await tester.pumpAndSettle();
        expect(find.text('우리 차'), findsOneWidget);
      });
    }
  });

  testWidgets('a removed member is gone even when the reload fails', (
    tester,
  ) async {
    final server = _Server();
    await shell(tester, server);
    await tab(tester, '우리 가족');
    await tap(tester, find.byTooltip('민수 구성원 제거'));
    server.loadFailure = StateError('offline');
    await tap(tester, find.text('공유 해제'));
    expect(find.text('민수님의 공유를 해제했어요.'), findsOneWidget);
    expect(find.text('민수'), findsNothing);
    expect(find.text('함께하는 가족 1명'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('a join that succeeds after the timeout is a join', (
    tester,
  ) async {
    final server = _JoinServer()..stall = Completer<void>();
    final invite = ValueNotifier<String?>('a' * 48);
    final controller = await shell(tester, server, invite: invite);
    await tap(tester, find.text('참여하기'));
    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(find.text(_slow), findsOneWidget);
    expect(invite.value, isNotNull);
    // A refresh that still shows no car settles nothing.
    await controller.refresh();
    await tester.pumpAndSettle();
    expect(invite.value, isNotNull);
    server.stall!.complete();
    await tester.pump();
    await controller.refresh();
    await tester.pumpAndSettle();
    expect(find.textContaining('이미 연결된 차량이 있어요'), findsNothing);
    expect(invite.value, isNull);
    expect(server.name, '지수');
    expect(controller.vehicle, isNotNull);
    // An invitation received later is a new one, and cannot be used.
    invite.value = 'b' * 48;
    await tester.pumpAndSettle();
    expect(find.textContaining('이미 연결된 차량이 있어요'), findsOneWidget);
  });

  testWidgets('a join seen before its answer times out is a join', (
    tester,
  ) async {
    final server = _JoinServer()..stall = Completer<void>();
    final invite = ValueNotifier<String?>('a' * 48);
    final controller = await shell(tester, server, invite: invite);
    await tap(tester, find.text('참여하기'));
    server.hasCar = true;
    await controller.refresh();
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(invite.value, isNull);
    expect(server.name, '지수');
    expect(find.textContaining('이미 연결된 차량이 있어요'), findsNothing);
  });

  group('a shared car that is gone', () {
    testWidgets('is not explained after a restart to someone who left it', (
      tester,
    ) async {
      final server = _Server(owner: false)..stall = Completer<void>();
      final preferences = await SharedPreferences.getInstance();
      final before = AppController(server, preferences: preferences);
      await before.initialize();
      final leaving = expectLater(before.leave(), throwsA(isA<AppException>()));
      await tester.pump(const Duration(seconds: 15));
      await leaving;
      before.dispose();
      server.stall!.complete();
      await tester.pump();
      final controller = await shell(tester, server);
      expect(controller.vehicle, isNull);
      expect(find.text(_shareEnded), findsNothing);
      // A car joined later is again someone else's to end.
      server.hasCar = true;
      await controller.refresh();
      server.hasCar = false;
      await controller.refresh();
      await tester.pumpAndSettle();
      expect(find.text(_shareEnded), findsOneWidget);
    });
    testWidgets('is explained', (tester) async {
      final server = _Server(owner: false);
      final controller = await shell(tester, server);
      server.hasCar = false;
      await controller.refresh();
      await tester.pumpAndSettle();
      expect(find.text('차량을 연결해 주세요'), findsOneWidget);
      expect(find.text(_shareEnded), findsOneWidget);
      server.hasCar = true;
      await controller.refresh();
      await tester.pumpAndSettle();
      expect(find.text(_shareEnded), findsNothing);
    });
    testWidgets('is explained after a refusal cleared it first', (
      tester,
    ) async {
      final server = _Server(owner: false);
      final controller = await shell(tester, server);
      server.loadFailure = const PostgrestException(
        message: 'not_member',
        code: '42501',
      );
      await controller.refresh();
      server
        ..loadFailure = null
        ..hasCar = false;
      await controller.refresh();
      await tester.pumpAndSettle();
      expect(find.text(_shareEnded), findsOneWidget);
    });
    testWidgets('is not explained to someone who left it', (tester) async {
      await shell(tester, _Server(owner: false));
      await tab(tester, '우리 가족');
      await tap(tester, find.text('이 차량에서 나가기'));
      await tap(tester, find.text('나가기'));
      await tester.pumpAndSettle();
      expect(find.text('차량을 연결해 주세요'), findsOneWidget);
      expect(find.text(_shareEnded), findsNothing);
    });
    testWidgets('is not explained to its owner', (tester) async {
      final server = _Server();
      final controller = await shell(tester, server);
      server.hasCar = false;
      await controller.refresh();
      await tester.pumpAndSettle();
      expect(find.text(_shareEnded), findsNothing);
    });
  });

  group('signing out', () {
    testWidgets('shows progress on its row and runs once', (tester) async {
      final done = Completer<void>();
      var calls = 0;
      await shell(
        tester,
        _Server(),
        onLogout: () {
          calls++;
          return done.future;
        },
      );
      await tab(tester, '설정');
      await tap(tester, find.text('로그아웃'));
      expect(find.text('로그아웃하는 중이에요…'), findsOneWidget);
      await tester.tap(find.text('로그아웃'));
      await tester.pump();
      expect(calls, 1);
      done.complete();
      await tester.pumpAndSettle();
    });
    testWidgets('from onboarding runs once and explains a failure', (
      tester,
    ) async {
      final done = Completer<void>();
      var calls = 0;
      await shell(
        tester,
        _Server(hasCar: false),
        onLogout: () {
          calls++;
          return done.future;
        },
      );
      await tap(tester, find.text('로그아웃'));
      expect(find.text('로그아웃하는 중이에요…'), findsOneWidget);
      await tester.tap(find.text('로그아웃하는 중이에요…'));
      await tester.pump();
      expect(calls, 1);
      done.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.widgetWithText(StatusNotice, _generic), findsOneWidget);
      expect(find.text('로그아웃'), findsOneWidget);
    });
  });

  group('account deletion', () {
    late _DeletingRepository repository;
    Future<TestAuth> settings(WidgetTester tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final auth = TestAuth()..signInAs('A');
      await tester.pumpWidget(
        CarcarApp(
          preferences: await SharedPreferences.getInstance(),
          client: TestClient(auth),
          repositoryFactory: (c) => repository = _DeletingRepository('A', auth),
        ),
      );
      await tester.pumpAndSettle();
      await tab(tester, '설정');
      return auth;
    }

    Future<void> delete(WidgetTester tester) async {
      await tap(tester, find.widgetWithText(ActionRow, '계정 삭제'));
      await tap(tester, find.widgetWithText(FilledButton, '계정 삭제'));
    }

    testWidgets('shows progress and is confirmed on the sign-in screen', (
      tester,
    ) async {
      final auth = await settings(tester);
      final stall = repository.stall = Completer<void>();
      await delete(tester);
      expect(find.text('계정을 삭제하는 중이에요…'), findsOneWidget);
      stall.complete();
      await tester.pumpAndSettle();
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(find.text('계정과 데이터를 삭제했어요.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    });
    testWidgets('keeps a failure on screen and claims nothing', (tester) async {
      final auth = await settings(tester);
      repository.failure = StateError('offline');
      await delete(tester);
      await tester.pumpAndSettle(const Duration(seconds: 6));
      expect(
        find.widgetWithText(StatusNotice, _generic).hitTestable(),
        findsOneWidget,
      );
      expect(find.text('계정을 삭제하는 중이에요…'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    });
  });

  testWidgets('a search of a capped history names its limit', (tester) async {
    const capped = '최근 200건에서 찾지 못했어요.';
    for (final (count, shown) in [(200, findsOneWidget), (199, findsNothing)]) {
      await shell(tester, _Server(recordCount: count));
      await tab(tester, '주차 이력');
      await tester.enterText(find.byType(TextField), '없는 곳');
      await tester.pumpAndSettle();
      expect(find.text(capped), shown);
      await tester.pumpWidget(const SizedBox());
    }
  });

  for (final configured in [false, true]) {
    testWidgets('a demo that cannot start says why (client: $configured)', (
      tester,
    ) async {
      final auth = TestAuth();
      await tester.pumpWidget(
        MaterialApp(
          home: AuthScreen(
            client: configured ? TestClient(auth) : null,
            onDemo: () async => throw const AppException('저장 공간을 확인해 주세요.'),
          ),
        ),
      );
      await tap(tester, find.text(configured ? '가입 없이 먼저 둘러보기' : '체험 시작하기'));
      expect(tester.takeException(), isNull);
      expect(find.text('저장 공간을 확인해 주세요.'), findsOneWidget);
      auth.dispose();
    });
  }

  testWidgets(
    'the finding sheet clears an old error and locks while it stops',
    (tester) async {
      Completer<Object?>? answer;
      messenger.setMockMethodCallHandler(_native, (call) async {
        if (call.method == 'startFinding') throw PlatformException(code: 'no');
        if (call.method == 'stopFinding') return answer!.future;
        return null;
      });
      late BuildContext context;
      final controller = AppController(_Server());
      addTearDown(controller.dispose);
      await controller.initialize();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Scaffold(
            body: Builder(
              builder: (inner) {
                context = inner;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      unawaited(
        openFinding(context, controller, await SharedPreferences.getInstance()),
      );
      await tester.pumpAndSettle();
      const failed = '표시를 시작하지 못했어요. 기기 설정을 확인해 주세요.';
      await tap(tester, find.text('표시 시작'));
      expect(find.text(failed), findsOneWidget);
      answer = Completer<Object?>();
      await tap(tester, find.text('표시 종료'));
      expect(find.text(failed), findsNothing);
      expect(
        tester
            .widget<RoundCloseButton>(find.byType(RoundCloseButton))
            .onPressed,
        isNull,
      );
      await tester.tapAt(const Offset(5, 5));
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SheetDialog), findsOneWidget);
      answer.complete(null);
      await tester.pumpAndSettle();
      expect(find.byType(SheetDialog), findsNothing);
      expect(find.text('차량 찾기 표시를 종료했어요.'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
