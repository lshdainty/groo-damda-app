import 'dart:io' show HttpException;
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart' show debugPrint;

import 'package:dio/dio.dart';

import 'package:groo_damda_app/core/auth/session_gate.dart';
import 'package:groo_damda_app/core/format/format_locale.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

/// 백엔드/네트워크 에러를 사용자 메시지로 변환할 수 있는 단일 형태.
class ApiException implements Exception {
  ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.cause,
  });

  /// 백엔드 도메인 에러 코드 (예: `AUTH_001`, `EXPENSE_404`) 또는 클라이언트 자체 코드.
  final String code;

  /// 사용자에게 표시 가능한 메시지 (백엔드 message 또는 fallback).
  final String message;

  final int? statusCode;
  final Object? cause;

  bool get isUnauthorized =>
      statusCode == 401 || code == 'AUTH_001' || isSessionEnded;

  /// 세션이 끝나 보내지 않았다(`SessionInterceptor`) — 서버에 닿지 않았다. 401 처럼 로그인 흐름이 맡으므로 따로 알리지 않는다.
  bool get isSessionEnded => code == kApiSessionEndedCode;

  bool get isForbidden => statusCode == 403 || code == 'AUTH_003';

  /// desk 이용을 해지한 계정으로 들어오려 한 것인가.
  ///
  /// desk-back `TokenExchangeService` 가 해지자의 토큰 교환을 이 코드로 끊는다.
  /// 이걸 못 알아보면 로그인 화면이 보통의 실패로 보고 원문을 그대로 띄우는데,
  /// 사용자는 왜 안 되는지 모른 채 다시 눌러 보게 된다.
  ///
  /// 문구가 아니라 **코드로** 본다 — 문구는 로케일마다 다르고 서버가 고치면 따라 바뀐다.
  bool get isWithdrawn => code == 'USER_021';

  /// 담다에서 로그아웃한 그루 계정 로그인으로 돌아온 인가코드인가(보안 점검 CLI-6).
  ///
  /// 담다 로그아웃은 담다만 끝내고 그루 계정 로그인은 남긴다. desk-back 은 로그아웃한 그
  /// 로그인을 기억해 두고, 같은 로그인으로 돌아온 `/auth/exchange-code` 를 401 · 이 코드로
  /// 거절한다 — 비밀번호를 다시 넣어 새 로그인을 만들어야 들어온다. 이걸 못 알아보면 보통의
  /// 로그인 실패로 보이고, 다시 눌러도 같은 거절만 되풀이된다.
  ///
  /// [isWithdrawn] 과 같이 문구가 아니라 **코드로** 본다.
  bool get isLoggedOutSsoLogin => code == 'AUTH_030';

  /// 그루 계정에 담다를 쓸 수 있는 권한이 없는가 — 인가코드 교환에서는 담다를 쓸 수 없는
  /// 그루 계정(서비스 목록에 담다가 없다)으로 로그인했다는 뜻이다.
  ///
  /// desk-back `TokenExchangeService` 가 403 · `AUTH_003`(AUTH_ACCESS_DENIED)으로 거절한다
  /// (해지한 계정은 따로 [isWithdrawn]). 그루 계정 로그인이 살아 있으면 다시 눌러도 같은 계정으로
  /// 코드가 나와 같은 거절이 되풀이된다 — 다음 로그인은 폼을 강제해 계정을 바꿀 수 있게 한다.
  ///
  /// [isWithdrawn] 과 같이 문구가 아니라 **코드로** 본다.
  bool get isServiceAccessDenied => code == 'AUTH_003';

  /// DioException 을 ApiException 으로 정규화.
  factory ApiException.fromDio(DioException e) {
    if (e.error is SessionEndedException) {
      return ApiException(
        code: kApiSessionEndedCode,
        message: _l().apiErrorServer,
        cause: e,
      );
    }
    final res = e.response;
    if (res != null) {
      final body = res.data;
      if (body is Map<String, dynamic>) {
        // 정상 에러는 서버가 로케일(ko/en) 메시지를 body.message 로 내려주므로 그대로 사용.
        // 아래 fallback 은 서버가 message 를 안 준 예외적 경우만 → 로케일 문구(코드는 code 에만, 03F-011a).
        return ApiException(
          code: _gatewayLost(res.statusCode)
              ? kApiNoResponseCode
              : body['code']?.toString() ?? 'HTTP_${res.statusCode}',
          message: body['message']?.toString() ?? _l().apiErrorServer,
          statusCode: res.statusCode,
          cause: e,
        );
      }
      // non-JSON 응답(게이트웨이 502 등) — 서버 메시지 없음. 코드 값은 message 에 섞지 않는다.
      // 502 · 504 는 게이트웨이 뒤에서 서버가 이미 처리했을 수 있다 — NO_RESPONSE(쓰기는 "확인하지 못했어요", 웹 2차 검수 M3).
      // 503 · 그 밖 5xx 는 실패 그대로.
      return ApiException(
        code: _gatewayLost(res.statusCode)
            ? kApiNoResponseCode
            : 'HTTP_${res.statusCode}',
        message: _l().apiErrorServer,
        statusCode: res.statusCode,
        cause: e,
      );
    }
    // 네트워크 무응답 — 서버 응답 자체가 없어 서버 메시지 불가, 로케일 문구. 글은 망 오류 두 갈래([networkErrorText]) —
    // 오프라인이면 "인터넷에 연결돼 있지 않아요. …", 아니면 "서버에 연결하지 못했어요. …". code 로 따로 글을 고르는 곳
    // (쓰기 NO_RESPONSE 의 "확인하지 못했어요" 등)은 이 기본값을 쓰지 않는다.
    // 요청은 나갔는데 응답 전에 끊겼으면(응답 기다리다 시간 초과 · 받는 중 연결 끊김) 서버가 처리했을 수 있다 —
    // [kApiNoResponseCode] 로 가른다(쓰기는 "확인하지 못했어요" 쪽, 검수 M3 확장). 연결 자체를 못 했으면(연결 실패 ·
    // 연결 시간 초과 · 보내는 중 시간 초과) 서버에 닿지 않았다 — NETWORK(실패).
    return ApiException(
      code: _sentButNoResponse(e) ? kApiNoResponseCode : 'NETWORK',
      message: networkErrorText(_l()),
      cause: e,
    );
  }

  /// 게이트웨이가 서버 응답을 잃었다(502 Bad Gateway · 504 Gateway Timeout) — 서버는 처리했을 수 있다.
  static bool _gatewayLost(int? status) => status == 502 || status == 504;

  static bool _sentButNoResponse(DioException e) => switch (e.type) {
    DioExceptionType.receiveTimeout => true,
    // 헤더를 받기 전에 연결이 닫혔다(dart:io HttpException) — 요청은 이미 나갔다
    DioExceptionType.unknown => e.error is HttpException,
    _ => false,
  };

  /// 응답을 읽지 못했다 — 형식이 다른 본문(`fromJson` 의 형 변환 · 날짜 · 숫자 풀기 실패). 서버는 받았을 수 있다.
  /// 화면 글은 고정 글([apiErrorServer] — 원문을 내지 않는다), 원문은 로그에만 남긴다.
  factory ApiException.parse(Object error, StackTrace stack) {
    debugPrint('ApiException.parse — 응답을 읽지 못했다: $error\n$stack');
    return ApiException(
      code: kApiParseErrorCode,
      message: _l().apiErrorServer,
      cause: error,
    );
  }

  @override
  String toString() => 'ApiException($code, $statusCode): $message';
}

/// 응답 형식 오류의 코드 — [ApiException.parse].
const String kApiParseErrorCode = 'PARSE';

/// 요청은 나갔는데 응답을 받지 못했다(응답 기다리다 시간 초과 · 받는 중 연결 끊김 · 게이트웨이 502 · 504) — [ApiException.fromDio].
/// 서버가 처리했을 수 있어 쓰기에서는 실패가 아니라 "확인하지 못했어요" 다.
const String kApiNoResponseCode = 'NO_RESPONSE';

/// 세션이 끝나 보내지 않은 요청 — [ApiException.isSessionEnded].
const String kApiSessionEndedCode = 'SESSION_ENDED';

/// 저장소 공용 — 요청 · 응답 풀기에서 난 오류를 [ApiException] 하나로 올린다(저장소마다 `catch (e, s)` 에서 부른다).
///
/// - [DioException] → [ApiException.fromDio]
/// - 응답 형식 오류([TypeError] · [FormatException]) → [ApiException.parse] — 저장 폼의 `on ApiException` 이 맨 위 Callout 으로,
///   불러오기는 실패 갈래로 받는다. 예전에는 아무도 잡지 않아 zone 으로 빠졌다(I-wrap-b2b 3)
/// - 그 밖(이미 [ApiException] 인 것 · 다른 오류)은 그대로 다시 던진다(스택 유지)
Never throwAsApiException(Object error, StackTrace stack) {
  if (error is DioException) throw ApiException.fromDio(error);
  if (error is TypeError || error is FormatException) {
    throw ApiException.parse(error, stack);
  }
  Error.throwWithStackTrace(error, stack);
}

/// 망 오류(서버에 닿지 못함 · 응답을 못 받음) 글 — 두 갈래. 기기가 오프라인이면([DeviceConnectivity.isOffline])
/// "인터넷에 연결돼 있지 않아요. 연결을 확인하고 다시 시도해주세요.", 아니면 "서버에 연결하지 못했어요. 잠시 뒤 다시 시도해주세요.".
/// 웹 offline · network 글과 같다. [ApiException.fromDio] 의 기본 message · 챗봇 · 가져오기 분석이 함께 쓴다.
String networkErrorText(AppLocalizations l) =>
    DeviceConnectivity.isOffline ? l.networkErrOffline : l.networkErrServer;

/// [networkErrorText] 의 앞 문장만 — [다시 시도] 가 붙은 스낵바용(snackbar.md 글: 액션이 있으면 한 문장, 버튼과 같은 말을
/// 되풀이하지 않는다). Callout + 액션은 두 문장 그대로 [networkErrorText] 를 쓴다.
String networkErrorShortText(AppLocalizations l) => DeviceConnectivity.isOffline
    ? l.networkErrOfflineShort
    : l.networkErrServerShort;

/// 지금 로케일의 문구 — 컨텍스트가 없는 곳이라 앱 로케일 설정으로 고른다(영어를 고른 경우만 en, 아니면 ko).
AppLocalizations _l() =>
    lookupAppLocalizations(Locale(localeIsEn() ? 'en' : 'ko'));
