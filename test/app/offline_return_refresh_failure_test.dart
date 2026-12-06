// 오프라인으로 화면에 돌아올 때의 다시 받기 실패 — "새로 고치지 못했어요." 한 번, 연달아 실패하면 다시 안 뜬다
// (skeleton.md "같은 내용을 다시 받을 때" 175 · 176행, groo-design #292).
//
// QA 2026-12-06 D3: 홈을 받고 60초를 기다린 뒤 오프라인으로 달력 탭에 갔다가 홈으로 돌아오면, 홈 조회 7개가 약 3초에 실패하는데
// "새로 고치지 못했어요." 가 아니라 "일부 정보를 불러오지 못했어요." + [다시 시도] 가 떴다. 다시 돌아오면 또 떴다.
// 달력이 처음 받던 참조(내 캘린더 등)가 홈으로 돌아온 뒤 실패해 참조 알림이 되고, 그 창이 홈의 새로 고침 알림을 가렸다. 탭을
// 옮길 때 실패 기록을 지워 같은 실패를 새 실패로 셌다.
//
// 진짜 `GrooDamdaApp` 을 `SessionScope`(앱의 실패 관찰자) 아래 띄우고, 가짜 서버가 망을 끊으면 dio 연결 오류를 낸다. 읽기 다시
// 시도(1초 · 2초)는 앱과 같은 인터셉터다. 시간은 가짜 시계로 잰다.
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
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/auth/oauth_link_listener.dart';
import 'package:groo_damda_app/core/auth/user.dart';
import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/core/network/interceptors/read_retry_interceptor.dart';
import 'package:groo_damda_app/core/storage/prefs_provider.dart';
import 'package:groo_damda_app/core/sync/query_freshness.dart';
import '../support/offline_shot.dart';
import '../support/plain_text.dart';

const _refresh = '새로 고치지 못했어요.';
const _reference = '일부 정보를 불러오지 못했어요.';

const _me = User(
  rowId: 1,
  userId: 'me',
  userName: '나',
  userEmail: 'me@example.com',
);

/// 망이 있으면 빈 값으로 답하고, 끊기면 dio 가 내는 연결 오류(Failed host lookup)를 낸다.
class _Server implements HttpClientAdapter {
  bool offline = false;
  final asked = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path.replaceFirst('/api/v1', '');
    asked.add(path);
    if (offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Failed host lookup: api.hangroo.io',
      );
    }
    final Object data = switch (path) {
      '/expense/categories' => {'categories': <Object>[]},
      '/expenses' => {'expenses': <Object>[]},
      '/expense/budgets' => {'budgets': <Object>[]},
      '/expenses/summary/range' => {
        'startDate': '2026-12-01',
        'endDate': '2026-12-31',
      },
      '/holidays' => {'holidays': <Object>[]},
      '/calendar/events' => {'events': <Object>[]},
      '/calendar/calendars' => {'calendars': <Object>[]},
      '/calendar/labels' => {'labels': <Object>[]},
      '/notifications' => {'notifications': <Object>[]},
      '/notifications/unread-count' => {'count': 0},
      _ => <String, Object>{},
    };
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': data}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _SignedIn extends AuthNotifier {
  @override
  Future<User?> build() async => _me;
}

class _Harness {
  _Harness(this.tester, this.server);
  final WidgetTester tester;
  final _Server server;
  DateTime now = DateTime(2026, 12, 6, 12);

  ProviderContainer get container => ProviderScope.containerOf(
    tester.element(find.byType(GrooDamdaApp)),
    listen: false,
  );

  Future<void> go(String path) async {
    container.read(routerProvider).go(path);
    await tester.pump();
  }

  Future<void> wait(Duration d) async {
    final end = d.inMilliseconds;
    for (var t = 0; t < end; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// 돌아온 뒤 알림이 처음 보인 때(ms) — [limit] 안에 없으면 null.
  Future<int?> firstNotice({
    Duration limit = const Duration(seconds: 6),
  }) async {
    for (var t = 100; t <= limit.inMilliseconds; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
      if (findText(_refresh).evaluate().isNotEmpty ||
          findText(_reference).evaluate().isNotEmpty) {
        return t;
      }
    }
    return null;
  }

  /// 떠 있는 알림 · 남은 타이머를 다 흘려보낸다.
  Future<void> drain() => tester.pump(const Duration(seconds: 15));
}

Future<_Harness> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({PrefsKeys.locale: 'ko'});
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/lifecycle',
    const StringCodec().encodeMessage(AppLifecycleState.resumed.toString()),
    (_) {},
  );
  final server = _Server();
  final h = _Harness(tester, server);
  await tester.pumpWidget(
    RepaintBoundary(
      key: offlineShotKey,
      child: SessionScope(
        overrides: [
          authProvider.overrideWith(_SignedIn.new),
          // 딥링크 플러그인이 없다 — 그림을 찍는 동안(진짜 비동기) 플러그인 호출이 끝나 오류가 나지 않게 끈다
          oauthLinkListenerProvider.overrideWithValue(null),
          dioProvider.overrideWith((ref) async {
            final dio = Dio(BaseOptions(baseUrl: 'https://api.invalid/api/v1'))
              ..httpClientAdapter = server;
            // 앱과 같은 읽기 다시 시도 — 연결 오류면 1초 · 2초 뒤 다시 보내고 약 3초에 실패한다
            dio.interceptors.insert(
              0,
              ReadRetryInterceptor(
                dio,
                noRetryPathPrefixes: kSecuritiesPathPrefixes,
              ),
            );
            return dio;
          }),
          freshnessClockProvider.overrideWithValue(() => h.now),
        ],
        child: const GrooDamdaApp(),
      ),
    ),
  );
  await h.wait(const Duration(seconds: 2));
  return h;
}

void main() {
  setUpAll(loadOfflineShotFonts);

  for (final (stay, label) in [
    (const Duration(seconds: 1), '1초 만에(달력이 아직 받는 중)'),
    (const Duration(seconds: 5), '5초 뒤에(달력이 실패를 보인 뒤)'),
  ]) {
    testWidgets(
      '홈 60초 뒤 오프라인 — 달력에 들렀다 $label 돌아오면 약 3초에 "새로 고치지 못했어요." 하나, 참조 알림 없음',
      (tester) async {
        final h = await _pumpApp(tester);
        expect(
          h.server.asked,
          contains('/expense/categories'),
          reason: '전제 — 홈을 받았다',
        );
        h.now = h.now.add(const Duration(seconds: 61));
        h.server.offline = true;

        await h.go('/calendar');
        await h.wait(stay);
        h.server.asked.clear();
        await h.go('/home');
        final at = await h.firstNotice();
        if (stay.inSeconds == 1) {
          // 띠가 다 올라온 뒤(나타나는 움직임) 찍는다
          await tester.pump(const Duration(milliseconds: 500));
          await offlineShot(tester, 'd3_return_home');
        }
        expect(
          h.server.asked,
          containsAll(['/expense/categories', '/dashboard/summary']),
          reason: '전제 — 돌아와 홈을 다시 받았다(60초 규칙)',
        );
        expect(
          findText(_reference),
          findsNothing,
          reason: '보던 내용이 있는 화면의 다시 받기 실패는 참조 알림이 아니다',
        );
        expect(findText(_refresh), findsOneWidget);
        // 1초 · 2초 뒤 다시 시도한 끝(약 3초) + 모으는 0.3초
        expect(at, inInclusiveRange(3000, 3600), reason: '알림이 뜬 때 ${at}ms');
        await h.drain();

        // 또 들렀다 돌아온다 — 연달아 실패하면 첫 실패만(탭을 옮겨도 이어 센다)
        await h.go('/calendar');
        await h.wait(stay);
        await h.go('/home');
        expect(await h.firstNotice(), isNull, reason: '연달아 실패 — 다시 띄우지 않는다');
        await h.drain();
      },
    );
  }

  // 사용자 결정 2026-12-07 2 · groo-design #293 — "새로 고치지 못했어요." 는 지금 보는 화면 기준. QA: 성공한 뒤 오프라인 → 달력 →
  // 홈. 달력 참조의 다시 받기 실패가 홈 실패보다 1초 먼저 알림을 띄웠다.
  testWidgets(
    '성공한 뒤 오프라인 → 달력 → 1초 만에 홈 — 달력의 다시 받기 실패로는 뜨지 않고, 홈 실패(약 3초) 때 하나',
    (tester) async {
      final h = await _pumpApp(tester);
      await h.go('/calendar');
      await h.wait(const Duration(seconds: 4));
      await h.go('/home');
      await h.wait(const Duration(seconds: 1));
      expect(findText(_refresh), findsNothing, reason: '전제 — 온라인');
      h.now = h.now.add(const Duration(seconds: 61));
      h.server.offline = true;

      await h.go('/calendar');
      await h.wait(const Duration(seconds: 1));
      expect(
        h.server.asked,
        contains('/calendar/calendars'),
        reason: '전제 — 달력이 받아 둔 참조를 다시 받는다(60초 규칙)',
      );
      await h.go('/home');
      final at = await h.firstNotice();
      expect(findText(_reference), findsNothing);
      expect(findText(_refresh), findsOneWidget);
      // 달력이 실패하는 때(돌아와서 약 2초)가 아니라 홈이 실패하는 때(약 3초)
      expect(at, inInclusiveRange(3000, 3600), reason: '알림이 뜬 때 ${at}ms');
      await h.drain();
    },
  );

  testWidgets('떠난 화면만 실패하면 조용하다 — 홈은 방금 받아 다시 받지 않는다', (tester) async {
    final h = await _pumpApp(tester);
    await h.go('/calendar');
    await h.wait(const Duration(seconds: 4));
    // 61초 뒤 홈을 온라인으로 다시 받는다 — 홈은 새것, 달력은 낡았다
    h.now = h.now.add(const Duration(seconds: 61));
    await h.go('/home');
    await h.wait(const Duration(seconds: 2));
    h.server.offline = true;

    await h.go('/calendar');
    await h.wait(const Duration(seconds: 1));
    h.server.asked.clear();
    await h.go('/home');
    int? noticed;
    for (var t = 100; t <= 6000; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
      if (t == 3500) await offlineShot(tester, 'leave_screen_quiet');
      if (findText(_refresh).evaluate().isNotEmpty ||
          findText(_reference).evaluate().isNotEmpty) {
        noticed ??= t;
      }
    }
    expect(noticed, isNull, reason: '알림이 뜬 때 ${noticed}ms');
    expect(
      h.server.asked.where((p) => p.startsWith('/dashboard')),
      isEmpty,
      reason: '전제 — 홈은 다시 받지 않았다',
    );
    // 알림 폴링(30초)이 끝 무렵 다시 시도 타이머를 남기지 않게 망을 돌려 둔다
    h.server.offline = false;
    await h.drain();
  });
}
