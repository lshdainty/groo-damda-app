// 오프라인으로 앱을 처음 켠다(QA D4) — 세션 확인(`/auth/check`)이 연결 오류로 실패해도 로그인 화면으로 가지 않는다.
// 약 3초(읽기 다시 시도 1초 · 2초)까지는 스플래시 그대로, 그 뒤 스플래시 자리에 실패("연결할 수 없어요") + 바닥 [다시 시도].
// 로그인 화면은 401 · 인증 만료일 때만이다(사용자 결정 2026-12-07 3).
//
// 서버 쪽 실패(5xx — 응답은 왔는데 실패)는 글을 나눈다: "서버에 연결할 수 없어요" / "잠시 뒤 다시 시도해주세요.", 읽기 다시
// 시도(1초 · 2초 뒤)를 마친 약 3초에. 온라인인데 응답이 아예 없으면 10초 한도에 연결 글이다(groo-design #295).
//
// 진짜 `GrooDamdaApp` 을 `SessionScope` 아래 띄우고 세션 확인도 진짜 `AuthNotifier` · `AuthRepository` 가 한다. 가짜 서버가
// 망을 끊으면 dio 연결 오류를 낸다. 읽기 다시 시도(1초 · 2초)는 앱과 같은 인터셉터다. 시간은 가짜 시계로 잰다.
//
// 연결 상태는 플러그인 채널(`dev.fluttercommunity.plus/connectivity_status`)을 가짜로 받아 흘린다 — 앱의 연결 감시 배선을
// 그대로 탄다.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/app.dart';
import 'package:groo_damda_app/app/router.dart';
import 'package:groo_damda_app/app/session_scope.dart';
import 'package:groo_damda_app/core/auth/oauth_link_listener.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/core/network/interceptors/read_retry_interceptor.dart';
import 'package:groo_damda_app/core/storage/prefs_provider.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import '../support/offline_shot.dart';
import '../support/plain_text.dart';

const _title = '연결할 수 없어요';
const _desc = '인터넷 연결을 확인하고 다시 시도해주세요.';
const _retry = '다시 시도';
const _serverTitle = '서버에 연결할 수 없어요';
const _serverDesc = '잠시 뒤 다시 시도해주세요.';

/// 세션 확인 — [offline] 이면 연결 오류, [unauthorized] 면 401, [serverError] 면 500, [hang] 이면 답하지 않는다(끊길 때까지),
/// 아니면 로그인한 사람.
class _Server implements HttpClientAdapter {
  bool offline = true;
  bool unauthorized = false;
  bool serverError = false;
  bool hang = false;
  int checks = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path.replaceFirst('/api/v1', '');
    if (path == '/auth/check') checks++;
    if (offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Failed host lookup: api.hangroo.io',
      );
    }
    if (path == '/auth/check' && hang) {
      // 10초 한도(ReadDeadlineAdapter)가 끊을 때까지 답하지 않는다
      await (cancelFuture ?? Completer<void>().future);
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'cancelled by deadline',
      );
    }
    if (path == '/auth/check' && serverError) {
      return _json({
        'success': false,
        'code': 'COMMON_500',
        'message': '서버 글은 내지 않는다',
      }, 500);
    }
    if (path == '/auth/check' && unauthorized) {
      return _json({
        'success': false,
        'code': 'AUTH_001',
        'message': '로그인이 필요해요',
      }, 401);
    }
    final Object? data = switch (path) {
      '/auth/check' => {
        'rowId': 1,
        'userId': 'me',
        'userName': '나',
        'userEmail': 'me@example.com',
      },
      // 들어간 뒤 홈이 받는 것 — 빈 값
      '/expense/categories' => {'categories': <Object>[]},
      '/expenses' => {'expenses': <Object>[]},
      '/expense/budgets' => {'budgets': <Object>[]},
      '/expenses/summary/range' => {
        'startDate': '2026-12-01',
        'endDate': '2026-12-31',
      },
      '/notifications' => {'notifications': <Object>[]},
      '/notifications/unread-count' => {'count': 0},
      _ => <String, Object>{},
    };
    return _json({'success': true, 'data': data}, 200);
  }

  ResponseBody _json(Object body, int status) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

/// 플러그인의 연결 상태 흐름 — [emit] 으로 상태를 흘린다(`['none']` · `['wifi']`).
class _Connectivity {
  MockStreamHandlerEventSink? _sink;
  void emit(String state) => _sink?.success([state]);
}

class _Harness {
  _Harness(this.tester, this.server, this.connectivity);
  final WidgetTester tester;
  final _Server server;
  final _Connectivity connectivity;

  String get location => ProviderScope.containerOf(
    tester.element(find.byType(GrooDamdaApp)),
    listen: false,
  ).read(routerProvider).state.matchedLocation;

  Future<void> wait(Duration d) async {
    for (var t = 0; t < d.inMilliseconds; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

Future<_Harness> _launch(
  WidgetTester tester, {
  bool offline = true,
  bool deviceWatch = false,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({PrefsKeys.locale: 'ko'});
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/lifecycle',
    const StringCodec().encodeMessage(AppLifecycleState.resumed.toString()),
    (_) {},
  );
  final connectivity = _Connectivity();
  tester.binding.defaultBinaryMessenger.setMockStreamHandler(
    const EventChannel('dev.fluttercommunity.plus/connectivity_status'),
    MockStreamHandler.inline(
      onListen: (_, sink) {
        connectivity._sink = sink;
        // 들을 때 지금 상태를 한 번 흘린다(플러그인과 같다)
        sink.success([offline ? 'none' : 'wifi']);
      },
      onCancel: (_) => connectivity._sink = null,
    ),
  );
  final server = _Server()..offline = offline;
  final h = _Harness(tester, server, connectivity);
  // 앱처럼(main.dart) 기기 연결 감시를 먼저 켠다 — 플러그인 흐름의 첫 값("연결 없음")은 이 감시가 받는다
  if (deviceWatch) DeviceConnectivity.start();
  await tester.pumpWidget(
    RepaintBoundary(
      key: offlineShotKey,
      child: SessionScope(
        overrides: [
          // 딥링크 플러그인이 없다
          oauthLinkListenerProvider.overrideWithValue(null),
          dioProvider.overrideWith((ref) async {
            // 가짜 시계 — 10초 한도 · 다시 시도 판단이 시험 시간을 본다
            DateTime now() => tester.binding.clock.now();
            final dio = Dio(BaseOptions(baseUrl: 'https://api.invalid/api/v1'))
              ..httpClientAdapter = ReadDeadlineAdapter(server, now: now);
            // 앱과 같은 읽기 다시 시도 · 10초 한도 — 연결 오류면 1초 · 2초 뒤 다시 보내고 약 3초에 실패한다
            dio.interceptors.insert(
              0,
              ReadRetryInterceptor(
                dio,
                noRetryPathPrefixes: kSecuritiesPathPrefixes,
                now: now,
              ),
            );
            return dio;
          }),
        ],
        child: const GrooDamdaApp(),
      ),
    ),
  );
  await tester.pump();
  return h;
}

/// 스플래시(로고 + 원) — 실패 화면 · 로그인 화면이 아니다.
void _expectSplash(_Harness h) {
  expect(h.location, '/');
  expect(findText(_title), findsNothing);
  expect(find.byKey(const ValueKey('splash-check-failed')), findsNothing);
}

void main() {
  setUpAll(loadOfflineShotFonts);
  // 연결 감시는 앱 전체 하나(정적)다 — 시험마다 새 가짜 흐름을 듣게 걷는다
  tearDown(DeviceConnectivity.debugReset);

  testWidgets(
    '오프라인 첫 실행 — 3초까지 스플래시, 그 뒤 스플래시 자리에 "연결할 수 없어요" + [다시 시도], 로그인 화면으로 가지 않는다',
    (tester) async {
      final h = await _launch(tester);
      await offlineShot(tester, 'd4_offline_first_launch_0s');
      await h.wait(const Duration(seconds: 1));
      await offlineShot(tester, 'd4_offline_first_launch_1s');
      // 실패 화면으로 넘어가는 때 — 처음 · 1초 · 2초 뒤 다시 보낸 끝(약 3초)
      int? at;
      for (var t = 1100; t <= 6000; t += 100) {
        await tester.pump(const Duration(milliseconds: 100));
        if (t < 2900) _expectSplash(h);
        // 3초 앞뒤 — 바로 앞은 스플래시, 바로 뒤는 실패 화면(150ms 로 나타난 뒤)
        if (t == 2900)
          await offlineShot(tester, 'd4_offline_first_launch_2_9s');
        if (t == 3300)
          await offlineShot(tester, 'd4_offline_first_launch_3_3s');
        if (at == null && findText(_title).evaluate().isNotEmpty) at = t;
        if (t == 3500) {
          // 3.5초 — 띠 · 원이 다 그려진 뒤 찍는다
          await offlineShot(tester, 'd4_offline_first_launch_3_5s');
        }
      }
      expect(h.server.checks, 3, reason: '처음 · 1초 · 2초 뒤 다시');
      expect(at, inInclusiveRange(2900, 3400), reason: '실패 화면이 뜬 때 ${at}ms');
      expect(h.location, '/', reason: '로그인 화면이 아니다 — 로그인이 풀린 게 아니다');
      expect(findText(_title), findsOneWidget);
      expect(findText(_desc), findsOneWidget);
      expect(findText(_retry), findsOneWidget);
      expect(findText(_serverTitle), findsNothing, reason: '연결 갈래 — 서버 글이 아니다');
      expect(findText('그루로 로그인'), findsNothing);

      // 계속 머문다 — 저절로 로그인 화면으로 넘어가지 않는다
      await h.wait(const Duration(seconds: 10));
      expect(h.location, '/');
      expect(findText(_title), findsOneWidget);

      // 망이 돌아왔다 — [다시 시도] 를 누르면 다시 확인해 들어간다
      h.server.offline = false;
      await tester.tap(findText(_retry));
      await h.wait(const Duration(seconds: 2));
      expect(h.location, '/home');
      expect(findText(_title), findsNothing);
      await h.wait(const Duration(seconds: 15));
    },
  );

  testWidgets('[다시 시도] 로 다시 확인하는 동안은 실패를 둔 채 버튼에 진행 원 — 또 실패하면 그대로 실패 화면', (
    tester,
  ) async {
    final h = await _launch(tester);
    await h.wait(const Duration(milliseconds: 3500));
    expect(findText(_title), findsOneWidget);
    final before = h.server.checks;
    await tester.tap(findText(_retry));
    await h.wait(const Duration(milliseconds: 1500));
    expect(h.location, '/');
    expect(findText(_title), findsOneWidget, reason: '스플래시로 돌아가지 않는다');
    expect(
      tester
          .widget<PButton>(find.byKey(const ValueKey('splash-check-retry')))
          .loading,
      isTrue,
      reason: '다시 확인하는 동안 버튼에 진행 원',
    );
    await h.wait(const Duration(seconds: 3));
    expect(h.server.checks, before + 3);
    expect(h.location, '/');
    expect(findText(_title), findsOneWidget);
    expect(
      tester
          .widget<PButton>(find.byKey(const ValueKey('splash-check-retry')))
          .loading,
      isFalse,
    );
  });

  testWidgets('망이 돌아오면 저절로 다시 확인해 들어간다(연결 상태 감시)', (tester) async {
    final h = await _launch(tester);
    await h.wait(const Duration(milliseconds: 3500));
    expect(findText(_title), findsOneWidget);
    final before = h.server.checks;
    h.server.offline = false;
    h.connectivity.emit('wifi');
    await h.wait(const Duration(seconds: 2));
    expect(h.server.checks, before + 1);
    expect(h.location, '/home');
    await h.wait(const Duration(seconds: 2));
    await offlineShot(tester, 'd4_online_again_auto_home');
    await h.wait(const Duration(seconds: 15));
  });

  testWidgets(
    '앱처럼 연결 감시가 먼저 켜져 첫 "연결 없음" 을 가져가도, 망이 돌아오면 저절로 다시 확인해 들어간다(QA 1c)',
    (tester) async {
      final h = await _launch(tester, deviceWatch: true);
      await h.wait(const Duration(milliseconds: 3500));
      expect(findText(_title), findsOneWidget);
      final before = h.server.checks;
      h.server.offline = false;
      h.connectivity.emit('wifi');
      await h.wait(const Duration(seconds: 2));
      expect(h.server.checks, before + 1, reason: '망이 돌아오면 세션을 다시 확인한다');
      expect(h.location, '/home');
      await h.wait(const Duration(seconds: 2));
      await offlineShot(tester, 'splash_device_watch_online_again_home');
      await h.wait(const Duration(seconds: 15));
    },
  );

  group('망 복귀 직후 확인이 연결 갈래로 실패하면 저절로 몇 번 더(QA 1c 간헐)', () {
    /// 오프라인 실패 화면에서 망이 붙는다 — 붙은 직후 확인은 응답이 없다(이름 풀이가 불안정한 10초).
    Future<_Harness> restoredButHanging(WidgetTester tester) async {
      final h = await _launch(tester, deviceWatch: true);
      await h.wait(const Duration(milliseconds: 3500));
      expect(findText(_title), findsOneWidget);
      h.server
        ..offline = false
        ..hang = true;
      h.connectivity.emit('wifi');
      return h;
    }

    /// 다시 확인이 끝날 때까지(버튼 진행 원이 걷힐 때까지) 100ms 씩 흘린다 — 걸린 시간(ms).
    Future<int> settleCheck(WidgetTester tester) async {
      bool loading() => tester
          .widget<PButton>(find.byKey(const ValueKey('splash-check-retry')))
          .loading;
      var t = 0;
      // 확인이 막 시작했으면 진행 원이 걸린 뒤부터 잰다
      while (!loading() && t < 1000) {
        await tester.pump(const Duration(milliseconds: 100));
        t += 100;
      }
      while (loading() && t < 20000) {
        await tester.pump(const Duration(milliseconds: 100));
        t += 100;
      }
      return t;
    }

    testWidgets('복귀 직후 확인이 10초 한도로 실패해도 2 · 4초 뒤 저절로 다시 확인해 들어간다', (
      tester,
    ) async {
      final h = await restoredButHanging(tester);
      final before = h.server.checks;
      // 복귀 직후 한 번 — 10초 한도로 끝나 연결 갈래 실패 화면 그대로
      final first = await settleCheck(tester);
      expect(first, inInclusiveRange(9900, 10600));
      expect(h.server.checks, before + 1);
      expect(findText(_title), findsOneWidget);
      // 2초 뒤 저절로 — 또 응답이 없다
      await h.wait(const Duration(milliseconds: 1800));
      expect(h.server.checks, before + 1, reason: '2초가 되기 전에는 다시 확인하지 않는다');
      await h.wait(const Duration(milliseconds: 400));
      expect(h.server.checks, before + 2, reason: '실패 2초 뒤 저절로 다시 확인');
      await settleCheck(tester);
      expect(findText(_title), findsOneWidget);
      // 이름 풀이가 자리 잡았다 — 4초 뒤 저절로 확인해 들어간다(사용자는 아무것도 누르지 않는다)
      h.server.hang = false;
      await h.wait(const Duration(milliseconds: 3800));
      expect(h.server.checks, before + 2, reason: '둘째 기다림은 4초');
      await h.wait(const Duration(milliseconds: 1500));
      expect(h.server.checks, before + 3);
      expect(h.location, '/home');
      await offlineShot(tester, 'splash_restore_hang_auto_home');
      await h.wait(const Duration(seconds: 15));
    });

    testWidgets('앱이 백그라운드로 가면 저절로 확인하기를 멈춘다', (tester) async {
      final h = await restoredButHanging(tester);
      await h.wait(const Duration(milliseconds: 10500));
      expect(findText(_title), findsOneWidget);
      final after = h.server.checks;
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/lifecycle',
          const StringCodec().encodeMessage(s.toString()),
          (_) {},
        );
      }
      await h.wait(const Duration(seconds: 40));
      expect(h.server.checks, after, reason: '백그라운드에서는 저절로 확인하지 않는다');
    });

    testWidgets('[다시 시도] 를 누르면 사용자가 맡는다 — 그 뒤로는 저절로 확인하지 않는다', (tester) async {
      final h = await restoredButHanging(tester);
      await h.wait(const Duration(milliseconds: 10500));
      await tester.tap(findText(_retry));
      await h.wait(const Duration(milliseconds: 10500));
      final after = h.server.checks;
      expect(findText(_title), findsOneWidget);
      await h.wait(const Duration(seconds: 40));
      expect(h.server.checks, after);
    });

    testWidgets('서버 갈래(5xx)로 실패하면 저절로 다시 확인하지 않는다 — [다시 시도] 몫', (tester) async {
      final h = await _launch(tester, deviceWatch: true);
      await h.wait(const Duration(milliseconds: 3500));
      expect(findText(_title), findsOneWidget);
      h.server
        ..offline = false
        ..serverError = true;
      h.connectivity.emit('wifi');
      // 복귀 직후 한 번(읽기 다시 시도 1초 · 2초 포함 약 3초)에 서버 갈래 실패
      await h.wait(const Duration(seconds: 4));
      expect(findText(_serverTitle), findsOneWidget);
      final after = h.server.checks;
      await h.wait(const Duration(seconds: 60));
      expect(h.server.checks, after, reason: '서버 갈래는 저절로 다시 확인하지 않는다');
      expect(findText(_serverTitle), findsOneWidget);
    });
  });

  testWidgets('세션이 없으면(401) 로그인 화면 — 실패 화면이 아니다', (tester) async {
    final h = await _launch(tester, offline: false);
    h.server.unauthorized = true;
    await h.wait(const Duration(seconds: 2));
    expect(h.location, '/login');
    expect(findText(_title), findsNothing);
  });

  testWidgets('망이 있는데 세션 확인이 401 이 되면(오프라인 → 온라인 → 만료) 로그인 화면으로 간다', (
    tester,
  ) async {
    final h = await _launch(tester);
    await h.wait(const Duration(milliseconds: 3500));
    expect(findText(_title), findsOneWidget);
    h.server
      ..offline = false
      ..unauthorized = true;
    await tester.tap(findText(_retry));
    await h.wait(const Duration(seconds: 2));
    expect(h.location, '/login');
  });

  group('서버 쪽 실패 · 응답 없음(groo-design #295)', () {
    testWidgets('5xx 가 세 번 오면 약 3초 뒤 "서버에 연결할 수 없어요" — 다시 시도(1초 · 2초)는 그대로', (
      tester,
    ) async {
      final h = await _launch(tester, offline: false);
      h.server.serverError = true;
      int? at;
      for (var t = 100; t <= 5000; t += 100) {
        await tester.pump(const Duration(milliseconds: 100));
        if (t < 2900) _expectSplash(h);
        if (at == null && findText(_serverTitle).evaluate().isNotEmpty) at = t;
      }
      expect(at, inInclusiveRange(2900, 3400), reason: '실패 화면이 뜬 때 ${at}ms');
      expect(h.server.checks, 3, reason: '처음 · 1초 · 2초 뒤 다시');
      expect(h.location, '/', reason: '로그인 화면이 아니다');
      expect(findText(_serverDesc), findsOneWidget);
      expect(findText(_title), findsNothing);
      expect(findText(_desc), findsNothing);
      expect(findText(_retry), findsOneWidget);
      expect(findTextContaining('서버 글은 내지 않는다'), findsNothing);
      await offlineShot(tester, 'splash_server_failed');

      // [다시 시도] — 서버가 살아나면 들어간다
      h.server.serverError = false;
      await tester.tap(findText(_retry));
      await h.wait(const Duration(seconds: 2));
      expect(h.location, '/home');
      await h.wait(const Duration(seconds: 15));
    });

    testWidgets('온라인인데 응답이 없으면 10초까지 스플래시, 그 뒤 연결 글', (tester) async {
      final h = await _launch(tester, offline: false);
      h.server.hang = true;
      int? at;
      for (var t = 100; t <= 12000; t += 100) {
        await tester.pump(const Duration(milliseconds: 100));
        if (t < 9900) _expectSplash(h);
        if (at == null && findText(_title).evaluate().isNotEmpty) at = t;
      }
      expect(at, inInclusiveRange(9900, 10400), reason: '실패 화면이 뜬 때 ${at}ms');
      expect(h.server.checks, 1, reason: '10초 한도를 넘겨 다시 보내지 않는다');
      expect(findText(_desc), findsOneWidget);
      expect(findText(_serverTitle), findsNothing);
      expect(h.location, '/');
    });
  });
}
