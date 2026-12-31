// 진짜 dioProvider 로 본다 — 세션이 끝나면 앞사람의 요청은 서버에 닿지 않고, 앞 세션의 늦은 답이 가져온 쿠키는 저장하지 않는다.
import 'dart:async';
import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/core/auth/auth_events.dart';
import 'package:groo_damda_app/core/auth/session_gate.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/core/network/interceptors/session_interceptor.dart';
import 'package:groo_damda_app/core/network/interceptors/log_interceptor.dart';

class _Wire implements HttpClientAdapter {
  final sent = <String>[];
  Completer<void>? hold;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    sent.add('${options.method} ${options.path}');
    await hold?.future;
    return ResponseBody.fromString(
      '{}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        HttpHeaders.setCookieHeader: ['t=new; Path=/'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// 읽는 동안 멈출 수 있는 쿠키 저장소.
class _SlowJar extends PersistCookieJar {
  _SlowJar() : super(ignoreExpires: true, storage: _Memory());
  Completer<void>? hold;

  @override
  Future<List<Cookie>> loadForRequest(Uri uri) async {
    final cookies = await super.loadForRequest(uri);
    await hold?.future;
    return cookies;
  }
}

class _Memory implements Storage {
  final _v = <String, String>{};
  @override
  Future<void> init(bool persistSession, bool ignoreExpires) async {}
  @override
  Future<String?> read(String key) async => _v[key];
  @override
  Future<void> write(String key, String value) async => _v[key] = value;
  @override
  Future<void> delete(String key) async => _v.remove(key);
  @override
  Future<void> deleteAll(List<String> keys) async => keys.forEach(_v.remove);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _SlowJar jar;
  late _Wire wire;
  late ProviderContainer container;
  late Dio dio;
  late SessionGate gate;

  setUp(() async {
    jar = _SlowJar();
    wire = _Wire();
    container = ProviderContainer.test(
      overrides: [cookieJarProvider.overrideWith((_) async => jar)],
    );
    dio = await container.read(dioProvider.future);
    dio.httpClientAdapter = wire;
    // 색 글자(ESC)를 찍는 로그 — CI 의 시험 보고(JUnit XML)가 그 글자를 읽지 못한다
    dio.interceptors.removeWhere((i) => i is AppLogInterceptor);
    gate = container.read(sessionGateProvider);
  });

  Future<Object?> failureOf(Future<void> f) async {
    try {
      await f;
      return null;
    } catch (e) {
      return e;
    }
  }

  test('끝난 뒤에는 쓰기도 읽기도 나가지 않고, 401 로도 다시 시도로도 번지지 않는다', () async {
    var blocked = 0;
    gate
      ..onWriteBlocked = (() => blocked++)
      ..end();
    final write = await failureOf(dio.post<void>('/memo'));
    final read = await failureOf(dio.get<void>('/memos'));
    for (final e in [write, read]) {
      final api = ApiException.fromDio(e! as DioException);
      expect(api.isSessionEnded, isTrue);
      expect(api.isUnauthorized, isTrue, reason: '로그인 흐름이 맡는다');
      expect(api.code, isNot(kApiNoResponseCode));
    }
    await Future<void>.delayed(Duration.zero);
    expect(wire.sent, isEmpty);
    expect(blocked, 1, reason: '쓰기만 센다');
    expect(container.read(sessionExpiredProvider), 0);
  });

  test('로그인 자체의 요청만 나간다', () async {
    gate.end();
    await dio.post<void>('/auth/exchange-code');
    await dio.get<void>('/auth/check');
    await dio.post<void>('/auth/logout');
    expect(await failureOf(dio.post<void>('/auth/embed-token')), isNotNull);
    expect(wire.sent, [
      'POST /auth/exchange-code',
      'GET /auth/check',
      'POST /auth/logout',
    ]);
  });

  test('쿠키를 읽는 사이 끝나도 나가지 않는다 — 문은 쿠키를 붙인 뒤에 본다', () async {
    final hold = jar.hold = Completer<void>();
    final request = failureOf(dio.post<void>('/memo'));
    await Future<void>.delayed(Duration.zero);
    gate.end();
    hold.complete();
    expect(await request, isNotNull);
    expect(wire.sent, isEmpty);
    final order = dio.interceptors.map((i) => i.runtimeType).toList();
    expect(
      order.indexOf(SessionCookieManager),
      lessThan(order.indexOf(SessionInterceptor)),
    );
  });

  test('앞 세션의 늦은 답이 가져온 쿠키는 저장하지 않고, 이어지는 세션의 것은 저장한다', () async {
    Future<int> stored() async =>
        (await jar.loadForRequest(Uri.parse(dio.options.baseUrl))).length;
    final hold = wire.hold = Completer<void>();
    final request = dio.post<void>('/memo');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(wire.sent, hasLength(1));
    gate.end();
    hold.complete();
    await request;
    expect(await stored(), 0);

    gate.confirm(1);
    await dio.post<void>('/memo');
    expect(await stored(), 1);
  });

  group('SessionGate', () {
    test('같은 사람이면 열고 다른 사람이면 닫힌 채 둔다', () {
      final g = SessionGate()..confirm(1);
      g
        ..end()
        ..confirm(1);
      expect(g.isOpen, isTrue);
      g
        ..end()
        ..confirm(2);
      expect(g.isOpen, isFalse);
    });

    test('교환이 거절되면 앞 상태로, 그사이 로그아웃했으면 닫힌 채', () {
      final g = SessionGate()..confirm(1);
      g.suspend()();
      expect(g.isOpen, isTrue);
      final reopen = g.suspend();
      g.end();
      reopen();
      expect(g.isOpen, isFalse);
    });

    test('로그인한 적 없는 컨테이너의 401 은 끝난 것이 아니다', () {
      var ended = 0;
      final g = SessionGate()..onEnded = (() => ended++);
      g.confirmNone();
      expect((g.isOpen, ended), (true, 0));
      g
        ..confirm(1)
        ..confirmNone();
      expect((g.isOpen, ended), (false, 1));
    });
  });
}
