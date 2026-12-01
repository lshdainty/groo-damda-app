/// 담다 챗봇 묻기 · 대화 이력 — 백엔드 `docs/assistant-api.md` §1 · §3 ~ §5. Dio baseUrl 이 이미 `/api/v1` 이다.
///
/// - 묻기는 흘려보내기 한 길(`POST /assistant/chat/stream`)이다. Dio `ResponseType.stream` + [CancelToken] 으로 읽는다.
///   오류 상태(시작 전 거절)의 본문도 흐름으로 온다 — 다 읽어 JSON 봉투의 `code` 를 꺼낸다.
/// - **저절로 다시 묻지 않는다** — 같은 질문에 요금이 두 번 든다. POST 라 읽기 재시도 인터셉터(GET 만)에 걸리지 않는다.
/// - **질문 · 답을 남기지 않는다** — 실패를 올릴 때 원인(DioException — 요청 본문을 쥐고 있다)을 떼어 낸다. 로그도 찍지 않는다.
/// - 실패는 화면이 제 자리에서 말한다 — 요청마다 [kSilentErrorToast] 를 싣는다.
library;

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/silent_error_toast.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_sse.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_chat.dart';

/// 흐름이 답 없이 끝났다 · 끊겼다 · 멈췄다 — 화면은 "답을 받지 못했어요" + [다시 묻기](요금 안내).
const String kAssistantCutCode = 'cut';

/// 사람이 시트를 닫거나 새 대화로 옮겨 끊었다 — 화면에 말하지 않는다.
class AssistantAskCancelled implements Exception {
  const AssistantAskCancelled();
}

class AssistantChatRepository {
  AssistantChatRepository(this._dio, {this.stall = kAssistantStallTimeout});
  final Dio _dio;

  /// 멈춤 시계 — 이 동안 아무것도 오지 않으면 끊는다(시험이 줄여 쓴다).
  final Duration stall;

  static final _silent = Options(extra: {kSilentErrorToast: true});

  /// 묻는다. 이벤트를 차례로 내고 끝난다. 실패는 [ApiException](코드만) · [AssistantAskCancelled] 로 던진다.
  /// 답(`answer`) 없이 끝난 흐름은 [kAssistantCutCode] 다.
  Stream<AssistantStreamEvent> ask({
    required String question,
    String? conversation,
    required CancelToken cancelToken,
  }) async* {
    final Response<ResponseBody> res;
    try {
      res = await _dio.post<ResponseBody>(
        '/assistant/chat/stream',
        data: {'question': question, 'conversation': ?conversation},
        options: Options(
          responseType: ResponseType.stream,
          // 시작 전 거절은 JSON 봉투로 온다 — 받을 수 있는 두 형식을 다 알린다.
          // 흐름만 적으면 서버가 봉투 대신 401(COMMON_411)을 낸다.
          headers: {'Accept': 'text/event-stream, application/json'},
          // 머리를 기다리는 시간도 멈춤 시계와 같게 — 그 뒤 청크 사이는 [parseAssistantSse] 가 잰다
          receiveTimeout: stall,
          extra: {kSilentErrorToast: true},
        ),
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      throw await _failure(e);
    }
    final body = res.data;
    if (body == null) throw _api(kAssistantCutCode, res.statusCode);
    final type = res.headers.value(Headers.contentTypeHeader) ?? '';
    if (!type.startsWith('text/event-stream')) {
      // 200 이어도 흐름이 아니면 봉투다 — 코드만 꺼낸다
      final json = await _readJson(body.stream);
      throw _api(_codeOf(json) ?? kAssistantCutCode, res.statusCode);
    }
    var answered = false;
    try {
      await for (final event in parseAssistantSse(body.stream, stall: stall)) {
        if (event is AssistantAnswerEvent) answered = true;
        yield event;
        if (event is AssistantDoneEvent || event is AssistantErrorEvent) {
          return;
        }
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel || cancelToken.isCancelled) {
        throw const AssistantAskCancelled();
      }
      if (answered) return; // 답은 이미 왔다 — 끝맺음만 끊겼다
      throw _api(kAssistantCutCode, null);
    } on AssistantAskCancelled {
      rethrow;
    } catch (_) {
      if (cancelToken.isCancelled) throw const AssistantAskCancelled();
      if (answered) return;
      throw _api(kAssistantCutCode, null);
    }
    if (cancelToken.isCancelled) throw const AssistantAskCancelled();
    if (!answered) throw _api(kAssistantCutCode, null);
  }

  /// 대화 목록 한 쪽 — 최근 순.
  Future<AssistantConversationPage> listConversations({
    int page = 0,
    int size = 20,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/assistant/conversations',
        queryParameters: {'page': page, 'size': size},
        options: _silent,
      );
      return AssistantConversationPage.fromJson(_data(res));
    } on DioException catch (e) {
      throw _strip(ApiException.fromDio(e));
    } on ApiException {
      rethrow;
    } catch (e, s) {
      throw ApiException.parse(e, s);
    }
  }

  Future<AssistantConversation> getConversation(String id) async {
    try {
      final res = await _dio.get<dynamic>(
        '/assistant/conversations/${Uri.encodeComponent(id)}',
        options: _silent,
      );
      return AssistantConversation.fromJson(_data(res));
    } on DioException catch (e) {
      throw _strip(ApiException.fromDio(e));
    } on ApiException {
      rethrow;
    } catch (e, s) {
      throw ApiException.parse(e, s);
    }
  }

  /// 하나 지우기 — 없거나 남의 것이어도 같은 성공이다.
  Future<void> deleteConversation(String id) async {
    try {
      await _dio.delete<dynamic>(
        '/assistant/conversations/${Uri.encodeComponent(id)}',
        options: _silent,
      );
    } on DioException catch (e) {
      throw _strip(ApiException.fromDio(e));
    }
  }

  Future<void> deleteAllConversations() async {
    try {
      await _dio.delete<dynamic>('/assistant/conversations', options: _silent);
    } on DioException catch (e) {
      throw _strip(ApiException.fromDio(e));
    }
  }

  /// 시작 전 실패 — 본문(흐름)을 다 읽어 봉투의 코드를 꺼낸다. 원인은 떼어 낸다(요청 본문 = 질문).
  Future<Object> _failure(DioException e) async {
    if (e.type == DioExceptionType.cancel) return const AssistantAskCancelled();
    final res = e.response;
    if (res == null) {
      // 닿지 못했다(NETWORK) · 보냈는데 응답 전에 끊겼다(NO_RESPONSE)
      return _api(ApiException.fromDio(e).code, null);
    }
    final data = res.data;
    Map<String, dynamic>? json;
    if (data is ResponseBody) {
      json = await _readJson(data.stream);
    } else if (data is Map<String, dynamic>) {
      json = data;
    }
    final code = _codeOf(json);
    if (code != null) return _api(code, res.statusCode);
    final status = res.statusCode;
    // 게이트웨이가 응답을 잃었다 — 서버는 이미 물었을 수 있다(끊김과 같다)
    if (status == 502 || status == 504) return _api(kAssistantCutCode, status);
    return _api('HTTP_$status', status);
  }

  static Future<Map<String, dynamic>?> _readJson(Stream<List<int>> s) async {
    try {
      final text = await s
          .cast<List<int>>()
          .transform(const Utf8Decoder(allowMalformed: true))
          .join();
      final v = jsonDecode(text);
      return v is Map<String, dynamic> ? v : null;
    } catch (_) {
      return null;
    }
  }

  static String? _codeOf(Map<String, dynamic>? json) {
    final code = json?['code'];
    return code is String && code.isNotEmpty ? code : null;
  }

  static ApiException _api(String code, int? status) =>
      ApiException(code: code, message: '', statusCode: status);

  static ApiException _strip(ApiException e) =>
      ApiException(code: e.code, message: e.message, statusCode: e.statusCode);

  static Map<String, dynamic> _data(Response<dynamic> res) =>
      (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
}
