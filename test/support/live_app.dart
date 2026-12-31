// 진짜 앱(라우터 · 셸 · 공용 틀)을 가짜 서버 위에 띄우는 틀 — 화면만 띄운 시험이 못 보는 것(뒤에 가려진 화면 · 떠 있는 탭 바)을 잰다.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/app.dart';
import 'package:groo_damda_app/app/router.dart';
import 'package:groo_damda_app/app/session_scope.dart';
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/auth/oauth_link_listener.dart';
import 'package:groo_damda_app/core/auth/user.dart';
import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/core/storage/prefs_provider.dart';

const _me = User(
  rowId: 1,
  userId: 'me',
  userName: '나',
  userEmail: 'me@example.com',
);

/// [broken] 으로 시작하는 주소는 500, 나머지는 빈 값으로 답한다. 응답은 0.3초 걸린다.
class LiveServer implements HttpClientAdapter {
  String? broken;

  static const _headers = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path.replaceFirst('/api/v1', '');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final down = broken;
    if (down != null && path.startsWith(down)) {
      return ResponseBody.fromString(
        jsonEncode({'success': false, 'code': 'X', 'message': 'x'}),
        500,
        headers: _headers,
      );
    }
    final Object data = switch (path) {
      '/expenses/summary/range' => {
        'startDate': '2026-12-01',
        'endDate': '2026-12-31',
      },
      '/calendar/calendars' => {
        'calendars': [
          {'rowId': 1, 'calendarName': '우리집', 'isDefault': true},
        ],
      },
      '/subscriptions/me' => {
        'planCode': 'PRO',
        'planName': '담다 Pro',
        'status': 'ACTIVE',
      },
      '/users/me/assistant' => {
        'available': true,
        'enabled': true,
        'consentRequired': false,
        'keyRegistered': true,
      },
      '/subscriptions/plans' ||
      '/users/me/sessions' ||
      '/oauth/providers' => <Object>[],
      '/users/me/features' => {
        'features': ['SECURITIES'],
        'connectedBrokers': ['TOSS', 'NAMU'],
        'primaryBroker': 'TOSS',
      },
      '/users/me/securities-credentials' => [
        for (final broker in ['TOSS', 'NAMU'])
          {'broker': broker, 'displayName': broker, 'connected': true},
      ],
      _ => <String, Object>{},
    };
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': data}),
      200,
      headers: _headers,
    );
  }

  @override
  void close({bool force = false}) {}
}

class _SignedIn extends AuthNotifier {
  @override
  Future<User?> build() async => _me;
}

/// 스켈레톤 · 진행 원은 끝나지 않는 그림이라 settle 하지 않고 시간을 흘린다.
Future<void> waitLive(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// 진짜 `GrooDamdaApp` 을 로그인한 채 띄우고 [path] 탭을 연다 — 서버만 가짜다.
Future<({LiveServer server, GoRouter router})> openLiveApp(
  WidgetTester tester,
  String path, {
  String? broken,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({PrefsKeys.locale: 'ko'});
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/lifecycle',
    const StringCodec().encodeMessage(AppLifecycleState.resumed.toString()),
    (_) {},
  );
  final server = LiveServer()..broken = broken;
  await tester.pumpWidget(
    SessionScope(
      overrides: [
        authProvider.overrideWith(_SignedIn.new),
        oauthLinkListenerProvider.overrideWithValue(null),
        dioProvider.overrideWith(
          (ref) async =>
              Dio(BaseOptions(baseUrl: 'https://api.invalid/api/v1'))
                ..httpClientAdapter = server,
        ),
      ],
      child: const GrooDamdaApp(),
    ),
  );
  await waitLive(tester, 1000);
  final router = ProviderScope.containerOf(
    tester.element(find.byType(GrooDamdaApp)),
    listen: false,
  ).read(routerProvider);
  router.go(path);
  await waitLive(tester, 1500);
  return (server: server, router: router);
}
