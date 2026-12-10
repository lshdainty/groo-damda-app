// 서버 문장이 없을 때의 폴백 — 영어 상수 · 코드가 섞인 문장 대신 로케일 문구(03F-011a). 코드는 code 에만 있다.
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';

DioException _e({Response<dynamic>? res}) => DioException(
  requestOptions: RequestOptions(path: '/x'),
  response: res,
);

void main() {
  tearDown(() {
    Intl.defaultLocale = null;
    DeviceConnectivity.debugOffline = false;
  });

  test('한국어 — 네트워크 · 비JSON 502 · message 없는 JSON', () {
    Intl.defaultLocale = 'ko';
    final net = ApiException.fromDio(_e());
    expect(net.code, 'NETWORK');
    // 기기는 온라인인데 서버에 닿지 못했다 — 망 오류 서버 갈래
    expect(net.message, '서버에 연결하지 못했어요. 잠시 뒤 다시 시도해주세요.');
    final bad = ApiException.fromDio(
      _e(
        res: Response(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: 502,
          data: 'Bad Gateway',
        ),
      ),
    );
    // 502 는 게이트웨이 뒤에서 서버가 처리했을 수 있다 — 쓰기에서 "확인하지 못했어요" 쪽(NO_RESPONSE)
    expect(bad.code, kApiNoResponseCode);
    expect(bad.statusCode, 502);
    expect(bad.message, '요청을 처리하지 못했어요. 잠시 뒤 다시 시도해주세요.');
    expect(bad.message.contains('502'), isFalse, reason: '코드를 문장에 섞지 않는다');
    final json = ApiException.fromDio(
      _e(
        res: Response(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: 500,
          data: <String, dynamic>{'code': 'X_1'},
        ),
      ),
    );
    expect(json.message, bad.message);
    expect(json.code, 'X_1');
  });

  test('502 · 504 는 NO_RESPONSE, 503 · 500 은 HTTP_코드(실패 그대로)', () {
    ApiException of(int status) => ApiException.fromDio(
      _e(
        res: Response(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: status,
          data: status == 504 ? <String, dynamic>{'code': 'GW'} : 'x',
        ),
      ),
    );
    expect(of(502).code, kApiNoResponseCode);
    expect(of(504).code, kApiNoResponseCode, reason: 'JSON 본문이 와도 게이트웨이 응답이다');
    expect(of(503).code, 'HTTP_503');
    expect(of(500).code, 'HTTP_500');
  });

  test('영어', () {
    Intl.defaultLocale = 'en';
    expect(
      ApiException.fromDio(_e()).message,
      "Couldn't connect to the server. Please try again in a moment.",
    );
    DeviceConnectivity.debugOffline = true;
    expect(
      ApiException.fromDio(_e()).message,
      "You're offline. Check your connection and try again.",
    );
  });

  group('응답 없음(NETWORK · NO_RESPONSE)의 기본 글은 망 오류 두 갈래', () {
    DioException timeout() => DioException(
      requestOptions: RequestOptions(path: '/x'),
      type: DioExceptionType.receiveTimeout,
    );

    test('오프라인이면 오프라인 글 — 연결 실패 · 응답 기다리다 끊김 모두', () {
      Intl.defaultLocale = 'ko';
      DeviceConnectivity.debugOffline = true;
      for (final e in [_e(), timeout()]) {
        final x = ApiException.fromDio(e);
        expect(x.message, '인터넷에 연결돼 있지 않아요. 연결을 확인하고 다시 시도해주세요.');
      }
    });

    test(
      '온라인인데 서버에 닿지 못했거나 응답을 못 받았으면 서버 글 — code 는 그대로(NETWORK · NO_RESPONSE)',
      () {
        Intl.defaultLocale = 'ko';
        final net = ApiException.fromDio(_e());
        final noResponse = ApiException.fromDio(timeout());
        expect(net.code, 'NETWORK');
        expect(noResponse.code, kApiNoResponseCode);
        for (final x in [net, noResponse]) {
          expect(x.message, '서버에 연결하지 못했어요. 잠시 뒤 다시 시도해주세요.');
        }
      },
    );

    test('옛 키(네트워크 불안정 글)는 arb · 생성 파일 · 코드 어디에도 없다', () {
      // 이 파일에 이름이 그대로 적히지 않게 이어 붙인다
      const old =
          'apiError'
          'Network';
      final hits = <String>[];
      for (final dir in ['lib', 'test']) {
        for (final f in Directory(dir).listSync(recursive: true)) {
          if (f is! File) continue;
          if (!f.path.endsWith('.dart') && !f.path.endsWith('.arb')) continue;
          if (f.readAsStringSync().contains(old)) hits.add(f.path);
        }
      }
      expect(hits, isEmpty);
    });
  });

  test('서버가 준 문장은 그대로', () {
    final r = ApiException.fromDio(
      _e(
        res: Response(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: 400,
          data: <String, dynamic>{'code': 'A', 'message': '서버 문장'},
        ),
      ),
    );
    expect(r.message, '서버 문장');
  });
}
