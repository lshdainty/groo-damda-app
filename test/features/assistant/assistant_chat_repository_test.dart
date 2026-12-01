// 묻기 · 이력 저장소 — 앱과 같은 Dio(dioProvider: 쿠키 · 401 · 언어 · 로그 · 읽기 재시도 인터셉터)에 가짜 어댑터만 끼운다.
// 언어 헤더 · 200 아닌 JSON 본문(흐름으로 온다) · 자동 재시도 없음 · 본문 로그 없음 · 취소 · 답 없이 끝난 흐름 · 이력 문.
// 진짜 요청 없음(모델을 부르지 않는다).
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/core/network/interceptors/read_retry_interceptor.dart';
import 'package:groo_damda_app/core/settings/user_locale.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_chat_repository.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_chat.dart';

const _secretQuestion = '지난달 식비 비밀질문-7731';

class _MemoryCookieStorage implements Storage {
  final _values = <String, String>{};
  @override
  Future<void> init(bool persistSession, bool ignoreExpires) async {}
  @override
  Future<String?> read(String key) async => _values[key];
  @override
  Future<void> write(String key, String value) async => _values[key] = value;
  @override
  Future<void> delete(String key) async => _values.remove(key);
  @override
  Future<void> deleteAll(List<String> keys) async =>
      keys.forEach(_values.remove);
}

typedef _Reply = ResponseBody Function(RequestOptions o);

class _Adapter implements HttpClientAdapter {
  _Adapter(this.reply);
  _Reply reply;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return reply(options);
  }

  @override
  void close({bool force = false}) {}
}

Stream<Uint8List> _bytes(String s) =>
    Stream.value(Uint8List.fromList(utf8.encode(s)));

ResponseBody _sse(String text) => ResponseBody(
  _bytes(text),
  200,
  headers: {
    Headers.contentTypeHeader: ['text/event-stream;charset=UTF-8'],
  },
);

ResponseBody _json(int status, Map<String, Object?> body) => ResponseBody(
  _bytes(jsonEncode(body)),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);

ResponseBody _fail(int status, String code) => _json(status, {
  'success': false,
  'code': code,
  'message': '서버 글 $code',
  'data': null,
});

const _answered =
    'event: progress\ndata: {"step":"check"}\n\n'
    'event: answer\ndata: {"answer":"답","outcome":"answered","conversation":"ABCDEFGHIJKLMNOPQRSTUVWX"}\n\n'
    'event: done\ndata: {}\n\n';

/// 앱과 같은 dio 를 만들고 어댑터만 바꾼다.
Future<(AssistantChatRepository, _Adapter, Dio)> _repo(_Reply reply) async {
  final container = ProviderContainer(
    overrides: [
      cookieJarProvider.overrideWith(
        (ref) async => PersistCookieJar(
          ignoreExpires: true,
          storage: _MemoryCookieStorage(),
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  final dio = await container.read(dioProvider.future);
  final adapter = _Adapter(reply);
  // 운영과 같이 읽기 10초 어댑터로 감싼다(묻기는 POST 라 그대로 지나간다)
  dio.httpClientAdapter = ReadDeadlineAdapter(adapter);
  return (AssistantChatRepository(dio), adapter, dio);
}

Future<List<AssistantStreamEvent>> _ask(
  AssistantChatRepository repo, {
  String? conversation,
  CancelToken? token,
}) => repo
    .ask(
      question: _secretQuestion,
      conversation: conversation,
      cancelToken: token ?? CancelToken(),
    )
    .toList();

Future<String> _codeOf(Future<Object?> f) async {
  try {
    await f;
  } on ApiException catch (e) {
    return e.code;
  }
  return 'NO_ERROR';
}

/// 로그 인터셉터의 줄(색 글자 ESC 가 섞인다)을 검사 출력에 흘리지 않는다 — CI 의 JUnit XML 이 ESC(27)를 받지 못한다.
void _quietTest(String name, Future<void> Function() body) => test(
  name,
  () => runZoned(
    body,
    zoneSpecification: ZoneSpecification(print: (_, _, _, _) {}),
  ),
);

void main() {
  tearDown(() => UserLocale.current = null);

  _quietTest('언어 — LangInterceptor 가 흐름 요청에도 Accept-Language 를 싣는다', () async {
    final (repo, adapter, _) = await _repo((_) => _sse(_answered));
    UserLocale.current = const Locale('en');
    await _ask(repo);
    UserLocale.current = const Locale('ko');
    await _ask(repo, conversation: 'ABCDEFGHIJKLMNOPQRSTUVWX');
    expect(adapter.requests[0].headers['Accept-Language'], 'en');
    expect(adapter.requests[1].headers['Accept-Language'], 'ko');
    expect(adapter.requests[0].path, '/assistant/chat/stream');
    expect(adapter.requests[0].method, 'POST');
    expect(adapter.requests[0].responseType, ResponseType.stream);
  });

  _quietTest('Accept — 흐름과 JSON 봉투 두 형식을 다 받는다고 알린다', () async {
    final (repo, adapter, _) = await _repo((_) => _sse(_answered));
    await _ask(repo);
    await _ask(repo, conversation: 'ABCDEFGHIJKLMNOPQRSTUVWX');
    for (final r in adapter.requests) {
      expect(r.headers['Accept'], 'text/event-stream, application/json');
    }
  });

  _quietTest('본문은 두 칸만 — 처음엔 conversation 없이, 다음엔 받은 표시 그대로', () async {
    final (repo, adapter, _) = await _repo((_) => _sse(_answered));
    final events = await _ask(repo);
    expect(
      events.whereType<AssistantAnswerEvent>().single.answer.conversation,
      'ABCDEFGHIJKLMNOPQRSTUVWX',
    );
    await _ask(repo, conversation: 'ABCDEFGHIJKLMNOPQRSTUVWX');
    expect(adapter.requests[0].data, {'question': _secretQuestion});
    expect(adapter.requests[1].data, {
      'question': _secretQuestion,
      'conversation': 'ABCDEFGHIJKLMNOPQRSTUVWX',
    });
  });

  _quietTest('200 아닌 상태 — 흐름으로 온 JSON 봉투를 다 읽어 code 를 꺼낸다', () async {
    for (final (status, code) in [
      (403, 'ASSIST_012'),
      (409, 'ASSIST_013'),
      (400, 'key_missing'),
      (429, 'daily_cost'),
      (429, 'daily_calls'),
      (429, 'too_many'),
      (429, 'busy'),
      (409, 'conversation_busy'),
      (502, 'ASSIST_009'),
      (504, 'ASSIST_010'),
      (404, 'unknown_conversation'),
    ]) {
      final (repo, _, _) = await _repo((_) => _fail(status, code));
      expect(await _codeOf(_ask(repo)), code, reason: '$status');
    }
  });

  _quietTest('200 인데 흐름이 아니면 봉투의 code', () async {
    final (repo, _, _) = await _repo((_) => _fail(200, 'ASSIST_011'));
    expect(await _codeOf(_ask(repo)), 'ASSIST_011');
  });

  _quietTest('JSON 이 아닌 게이트웨이 502 · 504 는 끊김(cut) — 서버가 물었을 수 있다', () async {
    for (final status in [502, 504]) {
      final (repo, _, _) = await _repo(
        (_) => ResponseBody(_bytes('<html>bad gateway</html>'), status),
      );
      expect(await _codeOf(_ask(repo)), kAssistantCutCode);
    }
  });

  _quietTest('자동으로 다시 묻지 않는다 — 5xx · 끊김이어도 요청은 한 번', () async {
    for (final reply in <_Reply>[
      (_) => _fail(503, 'model_busy'),
      (_) => _fail(500, 'server_error'),
      (_) => ResponseBody(_bytes('oops'), 503),
      (o) =>
          throw DioException.connectionError(requestOptions: o, reason: 'down'),
    ]) {
      final (repo, adapter, _) = await _repo(reply);
      await _codeOf(_ask(repo));
      // 재시도 인터셉터의 지연(1초 · 2초)이 지나도 더 나가지 않는다
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      expect(adapter.requests, hasLength(1));
    }
  });

  _quietTest('답 없이 끝난 흐름 · error 이벤트', () async {
    final (repo, _, _) = await _repo(
      (_) => _sse('event: progress\ndata: {"step":"think"}\n\n'),
    );
    expect(await _codeOf(_ask(repo)), kAssistantCutCode);

    final (repo2, _, _) = await _repo(
      (_) => _sse('event: error\ndata: {"error":"key_invalid"}\n\n'),
    );
    final events = await _ask(repo2);
    expect((events.single as AssistantErrorEvent).code, 'key_invalid');
  });

  _quietTest('취소 — 흐름 중에 끊으면 AssistantAskCancelled(화면에 말하지 않는다)', () async {
    final body = StreamController<Uint8List>();
    final (repo, _, _) = await _repo(
      (_) => ResponseBody(
        body.stream,
        200,
        headers: {
          Headers.contentTypeHeader: ['text/event-stream'],
        },
      ),
    );
    final token = CancelToken();
    final got = <AssistantStreamEvent>[];
    final done = Completer<Object?>();
    repo
        .ask(question: _secretQuestion, cancelToken: token)
        .listen(
          got.add,
          onError: (Object e) {
            if (!done.isCompleted) done.complete(e);
          },
          onDone: () {
            if (!done.isCompleted) done.complete(null);
          },
        );
    body.add(
      Uint8List.fromList(
        utf8.encode('event: progress\ndata: {"step":"docs"}\n\n'),
      ),
    );
    for (var i = 0; i < 100 && got.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    token.cancel();
    body.addError(
      DioException.requestCancelled(
        requestOptions: RequestOptions(),
        reason: 'cancel',
      ),
    );
    expect(await done.future, isA<AssistantAskCancelled>());
    expect(got.single, isA<AssistantProgressEvent>());
    await body.close();
  });

  _quietTest('본문 로그 없음 — 질문 · 답 글이 로그 · 오류에 실리지 않는다', () async {
    final printed = <String>[];
    final origDebugPrint = debugPrint;
    debugPrint = (String? m, {int? wrapWidth}) => printed.add(m ?? '');
    addTearDown(() => debugPrint = origDebugPrint);
    await runZoned(
      () async {
        final (repo, _, _) = await _repo((_) => _sse(_answered));
        await _ask(repo);
        final (repo2, _, _) = await _repo((_) => _fail(403, 'ASSIST_012'));
        try {
          await _ask(repo2);
        } on ApiException catch (e) {
          // 원인(요청 본문을 쥔 DioException)을 떼어 냈다
          expect(e.cause, isNull);
          expect(e.toString(), isNot(contains(_secretQuestion)));
        }
      },
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => printed.add(line),
      ),
    );
    expect(printed, isNotEmpty, reason: '로그 인터셉터가 돌았다(주소만)');
    expect(printed.join('\n'), isNot(contains(_secretQuestion)));
    expect(printed.join('\n'), isNot(contains('"answer"')));
  });

  _quietTest('이력 — 목록 · 하나 · 지우기 · 전부 지우기 문', () async {
    final (repo, adapter, _) = await _repo((o) {
      if (o.method == 'GET' && o.path == '/assistant/conversations') {
        return _json(200, {
          'success': true,
          'data': {
            'content': [
              {
                'id': 'c1',
                'title': '지난달 식비 얼마 썼어?',
                'turnCount': 3,
                'lastTurnAt': '2026-11-30T01:05:00',
                'closed': false,
              },
            ],
            'meta': {
              'page': 0,
              'size': 20,
              'totalElements': 21,
              'totalPages': 2,
            },
          },
        });
      }
      if (o.method == 'GET') {
        return _json(200, {
          'success': true,
          'data': {
            'id': 'c1',
            'title': 't',
            'closed': false,
            'canContinue': false,
            'lastTurnAt': '2026-11-30T01:05:00',
            'turns': [
              {
                'turnNo': 1,
                'question': 'q',
                'answer': 'a',
                'outcome': 'refused',
                'language': 'ko',
                'answeredAt': '2026-11-30T01:05:00',
              },
            ],
          },
        });
      }
      return _json(200, {'success': true, 'data': null});
    });
    final page = await repo.listConversations();
    expect(page.items.single.turnCount, 3);
    expect(page.hasNext, isTrue);
    final c = await repo.getConversation('c1');
    expect(c.canContinue, isFalse);
    expect(c.turns.single.blocked, isTrue);
    await repo.deleteConversation('c1');
    await repo.deleteAllConversations();
    expect(adapter.requests.map((r) => '${r.method} ${r.uri.path}').toList(), [
      'GET /api/v1/assistant/conversations',
      'GET /api/v1/assistant/conversations/c1',
      'DELETE /api/v1/assistant/conversations/c1',
      'DELETE /api/v1/assistant/conversations',
    ]);
    expect(adapter.requests.first.queryParameters, {'page': 0, 'size': 20});
  });
}
