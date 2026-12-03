import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/lock/app_lock.dart';
import 'package:groo_damda_app/core/lock/app_lock_gate.dart';
import 'package:groo_damda_app/core/lock/screen_protection.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/core/storage/prefs_provider.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

/// 화면 캡처 막기 스위치를 켠 동안의 네이티브 화면 보호.
///
/// 안드로이드는 FLAG_SECURE, iOS 는 백그라운드 가림막 — 둘 다 `porest/screen_privacy`
/// 채널의 `setProtected` 하나로 켜고 끈다. 여기서는 Dart 가 언제 무엇을 보내는지를 고정한다.
/// 앱 잠금 · 금액 가리기는 보호를 켜지 않는다(2026-12-03 사용자 결정) — 스위치만 본다.
const _channel = MethodChannel('porest/screen_privacy');

class _AlwaysUnlock extends AppLockAuth {
  _AlwaysUnlock() : super(LocalAuthentication());

  @override
  Future<bool> isDeviceSupported() async => true;

  @override
  Future<AppLockAuthResult> authenticate({
    required String reason,
    required String signInTitle,
    required String cancelLabel,
  }) async => AppLockAuthResult.success;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<bool> sent;

  setUp(() {
    sent = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          expect(call.method, 'setProtected');
          sent.add((call.arguments as Map)['on'] as bool);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [appLockAuthProvider.overrideWithValue(_AlwaysUnlock())],
    );
    addTearDown(c.dispose);
    return c;
  }

  group('screenProtectionWantedProvider', () {
    test('기본은 보호하지 않는다', () async {
      SharedPreferences.setMockInitialValues({});
      final c = container();
      await c.read(settingsProvider.future);
      expect(c.read(screenCaptureBlockEnabledProvider), false);
      expect(c.read(screenProtectionWantedProvider), false);
    });

    test('앱 잠금 · 금액 가리기를 켜 두어도 스위치가 꺼져 있으면 보호하지 않는다', () async {
      SharedPreferences.setMockInitialValues({
        PrefsKeys.appLock: true,
        PrefsKeys.hideCards: ['home.netWorth'],
      });
      final c = container();
      await c.read(settingsProvider.future);
      expect(c.read(appLockEnabledProvider), true);
      expect(c.read(anyHiddenProvider), true);
      expect(c.read(screenProtectionWantedProvider), false);
    });

    test('화면 캡처 막기를 켰으면 보호한다 — 잠금 · 가리기가 없어도', () async {
      SharedPreferences.setMockInitialValues({
        PrefsKeys.screenCaptureBlock: true,
      });
      final c = container();
      await c.read(settingsProvider.future);
      expect(c.read(screenProtectionWantedProvider), true);
    });

    test('스위치를 켜고 끄면 판단과 저장값이 같이 바뀐다', () async {
      SharedPreferences.setMockInitialValues({});
      final c = container();
      await c.read(settingsProvider.future);
      await c.read(settingsProvider.notifier).setScreenCaptureBlock(true);
      expect(c.read(screenProtectionWantedProvider), true);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(PrefsKeys.screenCaptureBlock), true);
      await c.read(settingsProvider.notifier).setScreenCaptureBlock(false);
      expect(c.read(screenProtectionWantedProvider), false);
      expect(prefs.getBool(PrefsKeys.screenCaptureBlock), false);
    });
  });

  group('ScreenProtection.apply', () {
    test('안드로이드 · iOS 에서는 채널로 값을 보낸다', () async {
      for (final p in [TargetPlatform.android, TargetPlatform.iOS]) {
        debugDefaultTargetPlatformOverride = p;
        await const ScreenProtection().apply(true);
        await const ScreenProtection().apply(false);
      }
      debugDefaultTargetPlatformOverride = null;
      expect(sent, [true, false, true, false]);
    });

    test('그 밖의 플랫폼에서는 보내지 않는다', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      await const ScreenProtection().apply(true);
      debugDefaultTargetPlatformOverride = null;
      expect(sent, isEmpty);
    });

    test('네이티브가 없거나 실패해도 던지지 않는다', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, (call) async {
            throw PlatformException(code: 'boom');
          });
      await expectLater(const ScreenProtection().apply(true), completes);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, null);
      await expectLater(const ScreenProtection().apply(true), completes);
    });
  });

  group('AppLockGate 가 보호를 켜고 끈다', () {
    Future<ProviderContainer> pumpGate(
      WidgetTester tester,
      Map<String, Object> prefs,
    ) async {
      SharedPreferences.setMockInitialValues(prefs);
      final c = container();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: GrooTheme.light(),
            locale: const Locale('ko'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) =>
                AppLockGate(child: child ?? const SizedBox()),
            home: const Text('콘텐츠'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return c;
    }

    testWidgets('스위치를 켠 채 시작하면 보호를 건다', (tester) async {
      await pumpGate(tester, {PrefsKeys.screenCaptureBlock: true});
      expect(sent.last, true);
    });

    testWidgets('잠금 · 가리기를 켠 채 시작해도 스위치가 꺼져 있으면 보호를 걸지 않는다', (tester) async {
      await pumpGate(tester, {
        PrefsKeys.appLock: true,
        PrefsKeys.hideCards: ['home.netWorth'],
      });
      expect(sent, isNotEmpty); // 시작할 때 지금 값(false)을 한 번 알린다
      expect(sent.contains(true), false);
    });

    testWidgets('아무것도 없으면 보호를 걸지 않는다', (tester) async {
      await pumpGate(tester, {});
      expect(sent.contains(true), false);
    });

    testWidgets('스위치를 켜고 끄면 보호도 바로 따라 켜고 끈다 — 같은 값은 다시 보내지 않는다', (
      tester,
    ) async {
      final c = await pumpGate(tester, {});
      sent.clear();

      await tester.runAsync(
        () => c.read(settingsProvider.notifier).setScreenCaptureBlock(true),
      );
      await tester.pump();
      expect(sent, [true]);

      // 잠금을 켜고 꺼도 보호에는 아무 일도 없다
      await tester.runAsync(
        () => c.read(settingsProvider.notifier).setAppLock(true),
      );
      await tester.pump();
      expect(sent, [true]);

      await tester.runAsync(
        () => c.read(settingsProvider.notifier).setScreenCaptureBlock(false),
      );
      await tester.pump();
      expect(sent, [true, false]);
    });

    testWidgets('앱이 앞으로 돌아오면 지금 값을 다시 보낸다', (tester) async {
      await pumpGate(tester, {PrefsKeys.screenCaptureBlock: true});
      sent.clear();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(sent, [true]);
    });
  });
}
