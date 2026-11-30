// 담다 챗봇 설정 — 상태 풀기 · 금액(정수 센트) · 키 모양(백엔드 ModelKey.SHAPE 와 같은 규칙) · 키를 남기지 않는 저장소.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_settings_repository.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_status.dart';

const _fakeKey = 'sk-ant-TESTONLY_not_a_real_key_0000';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.status, this.code);
  final int status;
  final String code;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final ok = status == 200;
    return ResponseBody.fromString(
      jsonEncode({
        'success': ok,
        'code': ok ? 'OK' : code,
        'message': '서버 원문',
        'data': ok
            ? {
                'available': true,
                'enabled': true,
                'consentRequired': false,
                'dailyCostLimit': '0.30',
                'dailyCostCustom': false,
                'dailyCostMax': '1.00',
                'keyRegistered': true,
                'keyRegisteredAt': '2026-11-30T01:06:00',
              }
            : null,
      }),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('AssistantCents — double 을 거치지 않는다', () {
    test('읽기', () {
      expect(AssistantCents.parse('0.30'), 30);
      expect(AssistantCents.parse('0.3'), 30);
      expect(AssistantCents.parse('1'), 100);
      expect(AssistantCents.parse('1.'), 100);
      expect(AssistantCents.parse('.5'), 50);
      expect(AssistantCents.parse('0.01'), 1);
      expect(AssistantCents.parse('0.001'), isNull);
      expect(AssistantCents.parse(''), isNull);
      expect(AssistantCents.parse('abc'), isNull);
      expect(AssistantCents.parse('-0.1'), isNull);
    });
    test('쓰기', () {
      expect(AssistantCents.format(30), '0.30');
      expect(AssistantCents.format(100), '1.00');
      expect(AssistantCents.format(1), '0.01');
    });
  });

  group('키 모양 — sk-ant- + [A-Za-z0-9_-]{9,249}, 앞뒤 공백 strip', () {
    test('맞음', () {
      expect(checkAssistantKey(_fakeKey), AssistantKeyShape.ok);
      expect(checkAssistantKey('  $_fakeKey\n'), AssistantKeyShape.ok);
      expect(checkAssistantKey('sk-ant-123456789'), AssistantKeyShape.ok);
      expect(checkAssistantKey('sk-ant-${'a' * 249}'), AssistantKeyShape.ok);
    });
    test('앞머리 · 글자 틀림 → 모양', () {
      expect(
        checkAssistantKey('sk-proj-abcdefghijk'),
        AssistantKeyShape.badFormat,
      );
      expect(
        checkAssistantKey('sk-ant-abc def ghij'),
        AssistantKeyShape.badFormat,
      );
      expect(checkAssistantKey(''), AssistantKeyShape.badFormat);
    });
    test('길이 밖 → 길이', () {
      expect(checkAssistantKey('sk-ant-12345678'), AssistantKeyShape.badLength);
      expect(
        checkAssistantKey('sk-ant-${'a' * 250}'),
        AssistantKeyShape.badLength,
      );
    });
  });

  test('상태 풀기 — 금액은 글자 그대로("0.30"), 숫자로 와도 받는다', () {
    final s = AssistantStatus.fromJson({
      'available': true,
      'enabled': false,
      'consentAt': null,
      'consentRequired': true,
      'dailyCostLimit': 0.3,
      'dailyCostCustom': false,
      'dailyCostMax': '1.00',
      'keyRegistered': false,
    });
    expect(s.dailyCostLimit, '0.30');
    expect(s.dailyCostMax, '1.00');
    expect(s.consentRequired, isTrue);
  });

  group('저장소 — 키를 실어 보내되 오류에는 남기지 않는다', () {
    test('보낸 본문은 apiKey 한 칸', () async {
      final adapter = _Adapter(200, 'OK');
      final repo = AssistantSettingsRepository(
        Dio()..httpClientAdapter = adapter,
      );
      final s = await repo.registerKey(_fakeKey);
      expect(adapter.requests.single.method, 'PUT');
      expect(adapter.requests.single.path, '/users/me/assistant/key');
      expect(adapter.requests.single.data, {'apiKey': _fakeKey});
      expect(adapter.requests.single.extra['silentErrorToast'], isTrue);
      expect(s.keyRegistered, isTrue);
    });

    test('거절(ASSIST_006) — 코드 · 상태만, 원인(요청)은 떼어 낸다', () async {
      final adapter = _Adapter(400, 'ASSIST_006');
      final repo = AssistantSettingsRepository(
        Dio()..httpClientAdapter = adapter,
      );
      Object? caught;
      try {
        await repo.registerKey(_fakeKey);
      } catch (e) {
        caught = e;
      }
      expect(caught, isA<ApiException>());
      final e = caught! as ApiException;
      expect(e.code, 'ASSIST_006');
      expect(e.statusCode, 400);
      expect(e.cause, isNull, reason: '원인은 RequestOptions.data 에 키를 쥔다');
      expect(e.toString().contains(_fakeKey), isFalse);
      expect(e.message.contains(_fakeKey), isFalse);
    });
  });
}
