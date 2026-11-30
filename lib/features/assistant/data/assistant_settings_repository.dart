/// 담다 챗봇 설정 — 백엔드 `docs/assistant-api.md` §1 의 설정 · 키 문. Dio baseUrl 이 이미 `/api/v1` 이다.
///
/// 실패는 화면이 제 자리에서 말한다 — 요청마다 [kSilentErrorToast] 를 싣는다.
library;

import 'package:dio/dio.dart';

import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/silent_error_toast.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_status.dart';

class AssistantSettingsRepository {
  AssistantSettingsRepository(this._dio);
  final Dio _dio;

  static final _silent = Options(extra: {kSilentErrorToast: true});

  Future<AssistantStatus> getStatus() async {
    try {
      final res = await _dio.get<dynamic>('/users/me/assistant');
      return AssistantStatus.fromJson(_data(res));
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  /// `PUT settings` — 준 칸만 보낸다. 상한은 글자로 보낸다("0.45").
  Future<AssistantStatus> updateSettings({
    bool? enabled,
    bool? consent,
    String? dailyCostLimit,
    bool resetDailyCostLimit = false,
  }) async {
    try {
      final res = await _dio.put<dynamic>(
        '/users/me/assistant/settings',
        data: {
          'enabled': ?enabled,
          'consent': ?consent,
          'dailyCostLimit': ?dailyCostLimit,
          if (resetDailyCostLimit) 'resetDailyCostLimit': true,
        },
        options: _silent,
      );
      return AssistantStatus.fromJson(_data(res));
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  /// 키 등록 · 바꾸기 — `{"apiKey": …}` 한 칸.
  ///
  /// **키를 남기지 않는다** — 실패를 올릴 때 원인(DioException)을 떼어 낸다. 원인은 요청(`RequestOptions.data`)을 쥐고
  /// 있어 그대로 두면 오류 보고 · 로그 · 디버거에 키가 실린다. 화면이 쓰는 것은 코드 · 상태뿐이다.
  Future<AssistantStatus> registerKey(String apiKey) async {
    try {
      final res = await _dio.put<dynamic>(
        '/users/me/assistant/key',
        data: {'apiKey': apiKey},
        options: _silent,
      );
      return AssistantStatus.fromJson(_data(res));
    } on DioException catch (e) {
      final api = ApiException.fromDio(e);
      throw ApiException(
        code: api.code,
        message: api.message,
        statusCode: api.statusCode,
      );
    } on Object {
      // 응답 풀기 실패 등 — 원인 글에도 요청이 섞일 수 있어 고정 코드만 올린다
      throw ApiException(code: kApiParseErrorCode, message: '');
    }
  }

  Future<AssistantStatus> deleteKey() async {
    try {
      final res = await _dio.delete<dynamic>(
        '/users/me/assistant/key',
        options: _silent,
      );
      return AssistantStatus.fromJson(_data(res));
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  static Map<String, dynamic> _data(Response<dynamic> res) =>
      (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
}
