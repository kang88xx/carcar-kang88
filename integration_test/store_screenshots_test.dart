import 'dart:io';

import 'package:carcar/core/app_controller.dart';
import 'package:carcar/core/repository.dart';
import 'package:carcar/main.dart' as app;
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture native demo screens for the store', (tester) async {
    expect(Platform.isIOS, isTrue);
    expect(const bool.fromEnvironment('CARCAR_STORE_SIMULATOR'), isTrue);
    const device = String.fromEnvironment('CARCAR_STORE_DEVICE_ID');
    expect(RegExp(r'^[0-9A-F-]{36}$').hasMatch(device), isTrue);
    expect(const String.fromEnvironment('SUPABASE_URL'), isEmpty);
    expect(const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'), isEmpty);
    const verifyWidget = bool.fromEnvironment('CARCAR_STORE_RENDER_WIDGET');
    final widgetReady = File('${Directory.systemTemp.path}/store-widget-ready');
    if (verifyWidget && await widgetReady.exists()) await widgetReady.delete();

    Future<void> settle() => tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 25),
    );
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await settle();
      await tester.tap(target);
      await settle();
    }

    Future<void> capture(String name) async {
      expect(tester.takeException(), isNull);
      // The host captures the native framebuffer, including the system status bar.
      debugPrintSynchronously('[CARCAR_STORE] capture:$name');
      await Future<void>.delayed(const Duration(seconds: 4));
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(DemoParkingRepository.storageKey);
    await prefs.setBool(AppController.floorIconPreferenceKey, false);
    await app.main();
    await settle();
    await tap(find.text('체험 시작하기'));
    await tap(find.text('주차 기록하기'));
    const label = 'B2 동문 P-027';
    final field = find.widgetWithText(TextField, '주차 위치');
    await tester.enterText(field, label);
    FocusManager.instance.primaryFocus?.unfocus();
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    await settle();
    expect(find.text('표지판 촬영'), findsOneWidget);
    await capture('02-parking-entry');

    await tap(find.text('체험 기록 저장'));
    expect(find.text(label), findsWidgets);
    // Capture the settled home after the temporary save notification closes.
    await Future<void>.delayed(const Duration(seconds: 5));
    await settle();
    expect(find.byType(SnackBar), findsNothing);
    await capture('01-home');

    await tap(find.text('추가 방법 보기'));
    expect(find.text('홈 화면에 주차 위치 두기'), findsOneWidget);
    await capture('03-widget');
    await tap(find.text('닫기'));

    await tap(find.text('주차 이력').last);
    expect(find.text(label), findsWidgets);
    await capture('04-history');

    await tap(find.text('우리 가족').last);
    expect(find.text('가족 · 예시'), findsOneWidget);
    await capture('05-family');
    if (verifyWidget) {
      final deadline = DateTime.now().add(const Duration(seconds: 35));
      while (!await widgetReady.exists() && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      expect(await widgetReady.readAsString(), label);
    }
    binding.reportData = {
      'localDemoSaveVerified': true,
      'savedPosition': label,
    };
  });
}
