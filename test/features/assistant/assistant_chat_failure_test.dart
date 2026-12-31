// 코드 → 문장 · 동작(백엔드 docs/assistant-api.md §6 코드 표 전부). 서버 message 는 쓰지 않는다 — 코드로만 고른다.
// 답 글 해석(문단 · 글머리 · 굵게, 주소를 링크로 만들지 않음)도 여기서 본다.
import 'dart:ui';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_answer_blocks.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_chat_failure.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_error_text.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/callout/p_callout.dart';

void main() {
  late AppLocalizations l;
  late AppLocalizations en;
  setUpAll(() async {
    l = await AppLocalizations.delegate.load(const Locale('ko'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  AssistantFailureView v(String code, [AppLocalizations? loc]) =>
      assistantFailureView(
        loc ?? l,
        code,
        dailyLimit: '0.30',
        resetTime: '오전 9:00',
      );

  test('§6 코드 표 — 코드마다 문장 · 톤 · 동작', () {
    const r = AssistantFailureAction.retry;
    const n = AssistantFailureAction.none;
    final want = <String, (String, PCalloutTone, AssistantFailureAction)>{
      'ASSIST_001': (l.assistantErrAssist001, PCalloutTone.critical, n),
      'ASSIST_002': (l.assistantErrAssist002, PCalloutTone.critical, n),
      'ASSIST_003': (l.assistantErrAssist003, PCalloutTone.warning, n),
      'ASSIST_004': (l.assistantChatErrRequest, PCalloutTone.critical, n),
      'ASSIST_009': (l.assistantChatErrAssist009, PCalloutTone.critical, r),
      'ASSIST_010': (l.assistantChatErrCut, PCalloutTone.critical, r),
      'ASSIST_011': (l.assistantChatErrAssist011, PCalloutTone.warning, n),
      'ASSIST_012': (l.assistantErrAssist012, PCalloutTone.warning, n),
      'ASSIST_013': (l.assistantChatClosedOther, PCalloutTone.informative, n),
      'bad_json': (l.assistantChatErrRequest, PCalloutTone.critical, n),
      'unknown_field': (l.assistantChatErrRequest, PCalloutTone.critical, n),
      'bad_question': (l.assistantChatErrRequest, PCalloutTone.critical, n),
      'bad_conversation': (l.assistantChatErrRequest, PCalloutTone.critical, n),
      'not_json': (l.assistantChatErrRequest, PCalloutTone.critical, n),
      'too_large': (l.assistantChatErrRequest, PCalloutTone.critical, n),
      'key_missing': (
        l.assistantChatNoKeyTitle,
        PCalloutTone.warning,
        AssistantFailureAction.reKey,
      ),
      'key_invalid': (
        l.assistantChatErrKeyInvalid,
        PCalloutTone.critical,
        AssistantFailureAction.reKey,
      ),
      'key_limited': (l.assistantChatErrKeyLimited, PCalloutTone.critical, n),
      'model_busy': (l.assistantChatErrCut, PCalloutTone.critical, r),
      'server_error': (l.assistantChatErrCut, PCalloutTone.critical, r),
      'timeout': (l.assistantChatErrCut, PCalloutTone.critical, r),
      'daily_cost': (
        l.assistantChatErrDailyCost(r'$0.30', '오전 9:00'),
        PCalloutTone.warning,
        AssistantFailureAction.settings,
      ),
      'daily_calls': (
        l.assistantChatErrDailyCalls('오전 9:00'),
        PCalloutTone.warning,
        AssistantFailureAction.settings,
      ),
      'too_many': (l.assistantChatErrTooMany, PCalloutTone.warning, n),
      'busy': (l.assistantChatErrBusy, PCalloutTone.warning, n),
      'conversation_busy': (
        l.assistantChatErrConversationBusy,
        PCalloutTone.warning,
        n,
      ),
      'unknown_conversation': (
        l.assistantChatErrUnknownConversation,
        PCalloutTone.informative,
        AssistantFailureAction.newChat,
      ),
      // 화면이 만든 코드 — 흐름이 답 없이 끝남 · 응답을 못 받음 · 닿지 못함
      'cut': (l.assistantChatErrCut, PCalloutTone.critical, r),
      'NO_RESPONSE': (l.assistantChatErrCut, PCalloutTone.critical, r),
      'HTTP_503': (l.assistantChatErrCut, PCalloutTone.critical, r),
      'NETWORK': (l.networkErrServer, PCalloutTone.critical, r),
      'SOMETHING_NEW': (l.assistantErrUnknown, PCalloutTone.critical, n),
    };
    for (final MapEntry(key: code, value: w) in want.entries) {
      final got = v(code);
      expect(got.text, w.$1, reason: code);
      expect(got.tone, w.$2, reason: code);
      expect(got.action, w.$3, reason: code);
    }
  });

  group('망 오류는 두 갈래 — 오프라인 · 서버 연결 실패(사용자 결정 2026-12-07)', () {
    tearDown(() => DeviceConnectivity.debugOffline = false);
    final net = ApiException(code: 'NETWORK', message: '');

    test('기기가 오프라인 — 인터넷에 연결돼 있지 않아요', () {
      DeviceConnectivity.debugOffline = true;
      expect(v('NETWORK').text, '인터넷에 연결돼 있지 않아요. 연결을 확인하고 다시 시도해주세요.');
      expect(
        v('NETWORK', en).text,
        "You're offline. Check your connection and try again.",
      );
      expect(v('NETWORK').action, AssistantFailureAction.retry);
      expect(
        assistantErrorText(l, net, action: AssistantAction.turnOn),
        '인터넷에 연결돼 있지 않아요. 연결을 확인하고 다시 시도해주세요.',
      );
    });

    test('온라인인데 연결만 실패 — 서버에 연결하지 못했어요', () {
      DeviceConnectivity.debugOffline = false;
      expect(v('NETWORK').text, '서버에 연결하지 못했어요. 잠시 뒤 다시 시도해주세요.');
      expect(
        v('NETWORK', en).text,
        "Couldn't connect to the server. Please try again in a moment.",
      );
      expect(v('NETWORK').action, AssistantFailureAction.retry);
      expect(
        assistantErrorText(en, net, action: AssistantAction.turnOn),
        "Couldn't connect to the server. Please try again in a moment.",
      );
    });

    test('연결 결과 — "연결 없음" 뿐일 때만 오프라인', () {
      expect(isOfflineResult(const [ConnectivityResult.none]), isTrue);
      expect(isOfflineResult(const [ConnectivityResult.wifi]), isFalse);
      expect(
        isOfflineResult(const [
          ConnectivityResult.none,
          ConnectivityResult.mobile,
        ]),
        isFalse,
      );
      expect(isOfflineResult(const []), isFalse);
    });
  });

  test('[다시 묻기] 는 요금 안내가 든 문장과만 같이 나온다', () {
    for (final code in [
      'ASSIST_009',
      'ASSIST_010',
      'model_busy',
      'server_error',
      'timeout',
      'cut',
      'NO_RESPONSE',
    ]) {
      expect(v(code).text, contains('요금'), reason: code);
      expect(v(code, en).text, contains('cost'), reason: code);
    }
  });

  test('하루 상한 — 금액은 \$ 를 붙이고 풀리는 시각은 UTC 자정을 기기 시각으로', () {
    expect(v('daily_cost').text, contains(r'$0.30'));
    final reset = assistantResetTime(now: DateTime.utc(2026, 12, 1, 3));
    final local = DateTime.utc(2026, 12, 2).toLocal();
    expect(reset, contains(local.minute.toString().padLeft(2, '0')));
  });

  group('답 글 해석', () {
    test('문단 · 글머리 · 굵게', () {
      final blocks = parseAnswerBlocks(
        '11월 식비는 **342,800원**이에요.\n지난달보다 적어요.\n\n'
        '- 외식 214,500원\n- 장보기 **128,300원**\n\n'
        '예산 화면에서 정할 수 있어요 [1]',
      );
      expect(blocks, hasLength(3));
      final p = blocks[0] as AnswerParagraph;
      expect(p.spans, const [
        AnswerSpan('11월 식비는 '),
        AnswerSpan('342,800원', bold: true),
        AnswerSpan('이에요.\n지난달보다 적어요.'),
      ]);
      final b = blocks[1] as AnswerBullets;
      expect(b.items, hasLength(2));
      expect(b.items[1].last, const AnswerSpan('128,300원', bold: true));
      expect(
        (blocks[2] as AnswerParagraph).spans.single.text,
        '예산 화면에서 정할 수 있어요 [1]',
      );
    });

    test('주소 · 마크다운 링크는 글 그대로 — 링크로 만들지 않는다', () {
      const text = '자세히는 https://evil.example/x 와 [여기](https://a.b) 를 보세요';
      final blocks = parseAnswerBlocks(text);
      final spans = (blocks.single as AnswerParagraph).spans;
      expect(spans.map((s) => s.text).join(), text);
      expect(spans.every((s) => !s.bold), isTrue);
    });

    test('짝 없는 ** 는 글 그대로', () {
      expect(parseAnswerSpans('a ** b'), const [AnswerSpan('a ** b')]);
    });
  });
}
