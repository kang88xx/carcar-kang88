import 'dart:io';
import 'dart:ui' as ui;

import 'package:carcar/core/app_controller.dart';
import 'package:carcar/core/models.dart';
import 'package:carcar/core/native_bridge.dart';
import 'package:carcar/core/repository.dart';
import 'package:carcar/main.dart' as app;
import 'package:carcar/features/profile_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Run on an isolated Android emulator or iOS Simulator, never a family phone.
/// This exercises the real platform channel and real SharedPreferences plugin.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('native demo saves, persists and exposes actual OCR', (
    tester,
  ) async {
    void checkpoint(String stage) {
      // Fixed labels only: never print credentials, URLs, or user records.
      debugPrintSynchronously('[CARCAR_QA] $stage');
    }

    Future<T> step<T>(String stage, Future<T> Function() action) async {
      checkpoint('$stage:before');
      final value = await action().timeout(const Duration(seconds: 25));
      checkpoint('$stage:after');
      return value;
    }

    var settleNumber = 0;
    Future<void> settle() async {
      final stage = 'settle-${++settleNumber}';
      await step(
        stage,
        () => tester.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 20),
        ),
      );
    }

    checkpoint('test-start');
    binding.reportData = <String, dynamic>{
      'platform': Platform.operatingSystem,
    };
    final preferences = await step(
      'preferences',
      SharedPreferences.getInstance,
    );
    await preferences.remove(DemoParkingRepository.storageKey);
    // The floor icon is a per-device switch that starts off. This run starts as
    // a device that has it switched on, so the real icon path and, on iPhone,
    // UIKit's two icon notices (first B2, then the saved B3) are exercised.
    await preferences.setBool(AppController.floorIconPreferenceKey, true);
    await step('app-main', app.main);
    await settle();
    await tester.ensureVisible(find.text('체험 시작하기'));
    await step('demo-open', () => tester.tap(find.text('체험 시작하기')));
    await settle();
    expect(find.text('마지막 주차 위치'), findsOneWidget);

    final recordButton = find.text('주차 기록하기');
    // Render the new scroll position before reading tap coordinates on-device.
    // Center the action so it stays clear of the bottom navigation boundary.
    await Scrollable.ensureVisible(
      tester.element(recordButton),
      alignment: 0.5,
    );
    await settle();
    expect(recordButton.hitTestable(), findsOneWidget);
    await tester.tap(recordButton);
    await settle();
    // The places offered above can push these below the fold of a small phone.
    await tester.ensureVisible(find.text('층·구역으로 입력'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('층·구역으로 입력'));
    await tester.pumpAndSettle();
    if (Platform.isIOS) {
      expect(find.text('지상'), findsOneWidget);
      expect(find.text('지하'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'B6'), findsNothing);
      expect(find.widgetWithText(TextField, '가족에게 남길 메모 (선택)'), findsNothing);
      expect(find.text('층수와 구역을 선택해 주세요.'), findsNothing);
      for (final row in [
        ['F1', 'F2', 'F3', 'F4', 'F5'],
        ['B1', 'B2', 'B3', 'B4', 'B5'],
        ['A', 'B', 'C', 'D', 'E', 'F'],
        ['가', '나', '다', '라', '마', '바'],
      ]) {
        final bounds = row
            .map(
              (label) => tester.getRect(find.widgetWithText(ChoiceChip, label)),
            )
            .toList();
        expect(
          bounds.every((rect) => (rect.top - bounds.first.top).abs() < 1),
          isTrue,
        );
      }
      binding.reportData!['iosParkingGroupsStayOnOneRow'] = true;
      await binding.takeScreenshot('native-parking-groups');
    }
    for (final label in ['B3', 'D']) {
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, label));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, label));
    }
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextField, '주차 번호 (선택)'), '52');
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    await settle();
    final save = find.text('체험 기록 저장');
    await tester.ensureVisible(save);
    await step('parking-save-tap', () => tester.tap(save));
    await settle();
    expect(find.text('52번'), findsOneWidget);

    binding.reportData!['savedPosition'] = 'B3 / D / 52';
    // Opening the form may scroll the home page. Capture the confirmed
    // position from the top after the transient save message has disappeared.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 1200));
    await settle();
    await tester.pump(const Duration(seconds: 5));
    await settle();
    expect(find.text('마지막 주차 위치').hitTestable(), findsOneWidget);
    expect(find.text('52번').hitTestable(), findsOneWidget);
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pump();
    }
    final screenshot = await step(
      'capture-home',
      () => binding.takeScreenshot('native-home'),
    );
    if (Platform.isAndroid) {
      // The Android adb runner also retrieves this device-local capture.
      await File(
        '${Directory.systemTemp.path}/carcar-native-home.png',
      ).writeAsBytes(screenshot);
    }

    if (Platform.isIOS) {
      // Read real capabilities without asking for notification permission or
      // changing the current launcher icon here. With the floor icon switched
      // on, the sync after the save above can show UIKit's real icon-change
      // alert. If that alert blocks interaction, the native UI harness must
      // dismiss it; never mock the bridge or switch the floor icon off to make
      // this scenario pass.
      checkpoint('confirmed-floor-icon:before');
      final iconDeadline = DateTime.now().add(const Duration(seconds: 30));
      LauncherIconState? confirmedIcon;
      do {
        confirmedIcon = await NativeBridge.launcherIconState().timeout(
          const Duration(seconds: 10),
        );
        if (confirmedIcon.iconId == 'floor_b3') break;
        await tester.pump(const Duration(milliseconds: 300));
      } while (DateTime.now().isBefore(iconDeadline));
      expect(
        confirmedIcon.iconId,
        'floor_b3',
        reason: 'Actual native icon must match the confirmed B3 parking record',
      );
      binding.reportData!['confirmedNativeFloorIcon'] = confirmedIcon.iconId;
      checkpoint('confirmed-floor-icon:after');
      checkpoint('icon-state:before');
      final iconBefore = await NativeBridge.launcherIconState().timeout(
        const Duration(seconds: 10),
      );
      checkpoint('icon-state:after');
      expect(iconBefore.supported, isTrue);
      checkpoint('icon-noop:before');
      final iconAfter =
          iconBefore.iconId == null ||
              NativeBridge.floorIconIds.contains(iconBefore.iconId)
          ? await NativeBridge.setLauncherIcon(
              iconBefore.iconId,
            ).timeout(const Duration(seconds: 10))
          : iconBefore; // Legacy color IDs are readable but cannot be newly applied.
      checkpoint('icon-noop:after');
      expect(iconAfter.supported, isTrue);
      expect(iconAfter.iconId, iconBefore.iconId);
      final iconReadBack = await NativeBridge.launcherIconState().timeout(
        const Duration(seconds: 10),
      );
      expect(iconReadBack.iconId, iconBefore.iconId);

      final push = await NativeBridge.pushStatus().timeout(
        const Duration(seconds: 10),
      );
      for (final key in ['supported', 'configured', 'granted', 'enabled']) {
        expect(push[key], isA<bool>(), reason: 'pushStatus.$key');
      }
      expect(push['supported'], isTrue);
      expect(push['configured'], isTrue);
      expect(push['provider'], 'apns');
      expect(push['environment'], 'sandbox');
      expect([
        'notDetermined',
        'denied',
        'authorized',
        'provisional',
        'ephemeral',
      ], contains(push['permission']));
      expect(
        push['granted'],
        ['authorized', 'provisional', 'ephemeral'].contains(push['permission']),
      );
      expect(push.containsKey('token'), isFalse);
      binding.reportData!['iosCapabilities'] = {
        'launcherIconsSupported': iconBefore.supported,
        'launcherCurrentIcon': iconBefore.iconId,
        'launcherNoOpConfirmed': true,
        'pushConfigured': push['configured'],
        'pushPermission': push['permission'],
        'pushGranted': push['granted'],
        'pushEnabled': push['enabled'],
        'pushProvider': push['provider'],
        'pushEnvironment': push['environment'],
        'pushRegistrationAttempted': false,
        'launcherManualChangeRequested': false,
        'launcherAutomaticChangeVerified': iconReadBack.iconId == 'floor_b3',
      };
    }

    final fresh = DemoParkingRepository(await SharedPreferences.getInstance());
    await fresh.initialize();
    final vehicle = (await fresh.vehicles()).first;
    final records = await fresh.records(vehicle.id);
    expect(records.first.spot, '52');
    expect(records.first.floor, 'B3');
    expect(records.first.zone, 'D');
    binding.reportData!['freshRepositoryPersistence'] = true;

    await tester.tap(find.text('주차 이력'));
    await settle();
    expect(find.text('D구역 · 52번'), findsOneWidget);
    binding.reportData!['historyVisible'] = true;
    await binding.takeScreenshot('native-history');

    if (Platform.isIOS) {
      await tester.tap(find.text('주차 위치').last);
      await settle();
      await tester.scrollUntilVisible(
        find.text('추가 방법 보기'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await settle();
      expect(find.text('추가 방법 보기').hitTestable(), findsOneWidget);
      await tester.tap(find.text('추가 방법 보기'));
      await settle();
      expect(find.text('홈 화면에 주차 위치 두기'), findsOneWidget);
      await binding.takeScreenshot('native-widget-guide');
      expect(find.text('위젯 설정으로 이동'), findsNothing);
      await tester.tap(find.text('닫기'));
      await settle();
      expect(find.text('홈 화면에 주차 위치 두기'), findsNothing);
      expect(find.text('위젯 설정'), findsNothing);
      binding.reportData!['widgetGuideClosesInPlace'] = true;
      final profileBefore = await fresh.profileName();
      final iconBefore = await NativeBridge.launcherIconState().timeout(
        const Duration(seconds: 10),
      );
      final pushBefore = await NativeBridge.pushStatus().timeout(
        const Duration(seconds: 10),
      );
      await tester.tap(find.text('설정'));
      await settle();
      expect(
        find
            .descendant(
              of: find.byKey(const ValueKey('app-shell-header')),
              matching: find.text('설정'),
            )
            .hitTestable(),
        findsOneWidget,
      );
      await binding.takeScreenshot('native-settings-top');

      Future<void> reveal(String label) async {
        await tester.scrollUntilVisible(
          find.text(label),
          300,
          scrollable: find.byType(Scrollable).first,
          maxScrolls: 12,
        );
        await settle();
        expect(find.text(label).hitTestable(), findsOneWidget);
      }

      await reveal('주차 층수 앱 아이콘');
      // Read the switch without tapping it: the icon must stay as it is.
      final floorIcon = tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, '주차 층수 앱 아이콘'),
      );
      expect(floorIcon.value, isTrue);
      expect(
        find.text(
          Platform.isIOS
              ? '켜면 층이 바뀔 때마다 iPhone이 확인 창을 띄워요.'
              : '켜면 저장한 층에 맞춰 앱 아이콘이 바뀌어요.',
        ),
        findsOneWidget,
      );
      await binding.takeScreenshot('native-launcher-floor');

      await reveal('알림');
      final familyToggle = tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, '가족 주차 알림'),
      );
      expect(familyToggle.value, isFalse);
      expect(familyToggle.onChanged, isNull);
      await binding.takeScreenshot('native-settings-notifications');

      await reveal('개인정보와 계정');
      await binding.takeScreenshot('native-settings-account');
      await reveal('내 이름');
      await tester.tap(find.text('내 이름'));
      await settle();
      final profileDialog = find.byType(ProfileEditorDialog);
      expect(profileDialog, findsOneWidget);
      final nameField = find.descendant(
        of: profileDialog,
        matching: find.widgetWithText(TextFormField, '가족에게 표시할 이름'),
      );
      await step('profile-form-ready', () async {
        final deadline = DateTime.now().add(const Duration(seconds: 10));
        while (nameField.evaluate().isEmpty &&
            DateTime.now().isBefore(deadline)) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(nameField.hitTestable(), findsOneWidget);
      });
      expect(
        tester.widget<TextFormField>(nameField).controller!.text,
        profileBefore,
      );
      await binding.takeScreenshot('native-profile-editor');
      await tester.tap(
        find.descendant(of: profileDialog, matching: find.text('취소')),
      );
      await settle();
      expect(profileDialog, findsNothing);

      final afterSettings = DemoParkingRepository(
        await SharedPreferences.getInstance(),
      );
      await afterSettings.initialize();
      expect(await afterSettings.profileName(), profileBefore);
      expect(
        (await afterSettings.vehicles()).map((item) => item.toJson()).toList(),
        (await fresh.vehicles()).map((item) => item.toJson()).toList(),
      );
      expect(
        (await afterSettings.records(
          vehicle.id,
        )).map((item) => item.toJson()).toList(),
        records.map((item) => item.toJson()).toList(),
      );
      final iconAfter = await NativeBridge.launcherIconState().timeout(
        const Duration(seconds: 10),
      );
      expect(iconAfter.iconId, iconBefore.iconId);
      final pushAfter = await NativeBridge.pushStatus().timeout(
        const Duration(seconds: 10),
      );
      for (final key in ['permission', 'granted', 'enabled']) {
        expect(pushAfter[key], pushBefore[key], reason: 'unchanged push.$key');
      }
      await tester.tap(find.text('주차 이력'));
      await settle();
      expect(find.text('D구역 · 52번'), findsOneWidget);
      binding.reportData!['iosSettingsInspection'] = {
        'launcherFloorSwitchShownOn': true,
        'demoFamilyNotificationsDisabled': true,
        'profileEditorCancelled': true,
        'profileVehiclesAndRecordsUnchanged': true,
        'launcherIconUnchanged': true,
        'notificationPermissionAndOptInUnchanged': true,
        'historyStillVisible': true,
        'authenticatedSettingsTested': false,
      };
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 900, 500),
      Paint()..color = Colors.white,
    );
    final text = TextPainter(
      text: const TextSpan(
        text: 'B2\nC24',
        style: TextStyle(
          fontSize: 150,
          color: Colors.black,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 850);
    text.paint(canvas, const Offset(40, 40));
    final image = await recorder.endRecording().toImage(900, 500);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final fixture = File('${Directory.systemTemp.path}/carcar-ocr-sign.png');
    await fixture.writeAsBytes(png!.buffer.asUint8List());
    final lines = await NativeBridge.recognizeText(
      fixture.path,
    ).timeout(const Duration(seconds: 45));
    final recognized = lines.map((line) => line.text).join('\n');
    final suggestion = parseParkingText(recognized);
    expect(readSign(lines).picked.join(' '), recognized.replaceAll('\n', ' '));
    expect(lines.every((line) => line.height > 0 && line.width > 0), isTrue);
    expect(lines.first.top, lessThan(lines.last.top));
    expect(suggestion.floor, 'B2');
    expect(suggestion.zone, 'C');
    expect(suggestion.spot, '24');
    binding.reportData!['ocrFixtureResult'] = recognized;
    binding.reportData!['ocrFixtureParsed'] = 'B2 / C / 24';
    image.dispose();
    await fixture.delete();
    expect(tester.takeException(), isNull);
    checkpoint('test-complete');
  }, timeout: const Timeout(Duration(minutes: 4)));
}
