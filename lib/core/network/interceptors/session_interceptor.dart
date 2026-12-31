import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';

import 'package:groo_damda_app/core/auth/session_gate.dart';

const String _serialKey = '_sessionSerial';

/// 세션이 끝난 컨테이너의 요청을 막는다([SessionGate]) — 로그인 자체의 요청만 나간다.
///
/// **쿠키를 붙이는 인터셉터 뒤에** 둔다. 쿠키를 읽는 동안 문이 닫힐 수 있어, 붙인 다음에 봐야 "열려 있었으니 이 쿠키는 앞사람
/// 것" 이 맞다. 막은 요청은 뒤 인터셉터(401 처리 · 로그)와 읽기 다시 시도를 거치지 않는다.
class SessionInterceptor extends Interceptor {
  SessionInterceptor(this._gate);
  final SessionGate _gate;

  /// 로그인 · 로그아웃이 보내는 것. `/auth/embed-token` 처럼 로그인한 사람의 요청은 넣지 않는다.
  static const _signInPaths = <String>{
    '/auth/exchange-code',
    '/auth/check',
    '/auth/logout',
  };

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!_gate.isOpen && !_signInPaths.contains(options.path)) {
      if (options.method.toUpperCase() != 'GET') _gate.onWriteBlocked?.call();
      return handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.cancel,
          error: const SessionEndedException(),
        ),
      );
    }
    options.extra[_serialKey] = _gate.serial;
    handler.next(options);
  }
}

/// 앞 세션에 보낸 요청의 늦은 답이 가져온 쿠키는 저장하지 않는다.
///
/// 서버는 보통 요청의 답에도 새 토큰 쿠키를 실어 로그인을 잇는다. 앞사람의 답이 새 사람의 로그인 뒤에 오면 기기의 쿠키가 다시
/// 앞사람 것이 되고, 로그아웃 뒤에 오면 지운 쿠키가 되살아난다.
class SessionCookieManager extends CookieManager {
  SessionCookieManager(super.cookieJar, this._gate);
  final SessionGate _gate;

  bool _late(RequestOptions options) {
    final sent = options.extra[_serialKey];
    return sent != null && sent != _gate.serial;
  }

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    if (_late(response.requestOptions)) return handler.next(response);
    await super.onResponse(response, handler);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (_late(err.requestOptions)) return handler.next(err);
    await super.onError(err, handler);
  }
}
