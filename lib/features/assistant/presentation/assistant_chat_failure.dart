import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_chat_repository.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_error_text.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/callout/p_callout.dart';

/// 답이 오지 않은 턴 아래의 동작(문서 §6 "화면이 할 일").
enum AssistantFailureAction {
  /// 동작 없음 — 잠시 뒤 · 화면 버그.
  none,

  /// [다시 묻기] — 요금 안내가 든 문장과 같이만 둔다. 사람이 누를 때만 보낸다.
  retry,

  /// [키 다시 넣기] — 상태를 다시 받고 키 넣기로.
  reKey,

  /// [설정으로] — 하루 상한 바꾸기.
  settings,

  /// [새 대화].
  newChat,
}

/// 코드 → 문장 · 톤 · 동작. 서버 `message` 는 쓰지 않는다(화면 문장은 i18n 몫).
class AssistantFailureView {
  const AssistantFailureView(this.text, this.tone, this.action);
  final String text;
  final PCalloutTone tone;
  final AssistantFailureAction action;
}

/// 하루 상한이 풀리는 시각 — UTC 자정을 기기 시각으로(한국이면 오전 9:00).
String assistantResetTime({DateTime? now}) {
  final n = (now ?? DateTime.now()).toUtc();
  return timeOfDay12(DateTime.utc(n.year, n.month, n.day + 1).toLocal());
}

final _http5xx = RegExp(r'^HTTP_5\d\d$');

/// 코드마다의 문장(문서 §6 코드 표 전부). [dailyLimit] 은 "0.30" 꼴, [resetTime] 은 [assistantResetTime].
AssistantFailureView assistantFailureView(
  AppLocalizations l,
  String code, {
  required String dailyLimit,
  required String resetTime,
}) {
  const crit = PCalloutTone.critical;
  const warn = PCalloutTone.warning;
  const info = PCalloutTone.informative;
  const none = AssistantFailureAction.none;
  const retry = AssistantFailureAction.retry;
  return switch (code) {
    // 쓸 수 없음
    'ASSIST_001' => AssistantFailureView(l.assistantErrAssist001, crit, none),
    'ASSIST_002' => AssistantFailureView(l.assistantErrAssist002, crit, none),
    // 켜기 · 동의 · 키 없음 — 시트 · Result Section 으로 넘기지만, 문장이 필요하면 이것
    'ASSIST_003' => AssistantFailureView(l.assistantErrAssist003, warn, none),
    'ASSIST_012' => AssistantFailureView(l.assistantErrAssist012, warn, none),
    'key_missing' => AssistantFailureView(
      l.assistantChatNoKeyTitle,
      warn,
      AssistantFailureAction.reKey,
    ),
    // 키
    'key_invalid' => AssistantFailureView(
      l.assistantChatErrKeyInvalid,
      crit,
      AssistantFailureAction.reKey,
    ),
    'key_limited' => AssistantFailureView(
      l.assistantChatErrKeyLimited,
      crit,
      none,
    ),
    // 하루 상한
    'daily_cost' => AssistantFailureView(
      l.assistantChatErrDailyCost(assistantDollars(dailyLimit), resetTime),
      warn,
      AssistantFailureAction.settings,
    ),
    'daily_calls' => AssistantFailureView(
      l.assistantChatErrDailyCalls(resetTime),
      warn,
      AssistantFailureAction.settings,
    ),
    // 답을 받지 못함 — [다시 묻기](요금 안내)
    'ASSIST_009' => AssistantFailureView(
      l.assistantChatErrAssist009,
      crit,
      retry,
    ),
    'ASSIST_010' ||
    'model_busy' ||
    'server_error' ||
    'timeout' ||
    kAssistantCutCode ||
    kApiNoResponseCode ||
    kApiParseErrorCode => AssistantFailureView(
      l.assistantChatErrCut,
      crit,
      retry,
    ),
    'NETWORK' => AssistantFailureView(assistantNetworkText(l), crit, retry),
    // 잠시 뒤
    'ASSIST_011' => AssistantFailureView(
      l.assistantChatErrAssist011,
      warn,
      none,
    ),
    'too_many' => AssistantFailureView(l.assistantChatErrTooMany, warn, none),
    'busy' => AssistantFailureView(l.assistantChatErrBusy, warn, none),
    'conversation_busy' => AssistantFailureView(
      l.assistantChatErrConversationBusy,
      warn,
      none,
    ),
    // 대화
    'unknown_conversation' => AssistantFailureView(
      l.assistantChatErrUnknownConversation,
      info,
      AssistantFailureAction.newChat,
    ),
    'ASSIST_013' => AssistantFailureView(
      l.assistantChatClosedOther,
      info,
      none,
    ),
    // 본문 모양 — 화면 버그
    'bad_json' ||
    'unknown_field' ||
    'bad_question' ||
    'bad_conversation' ||
    'not_json' ||
    'too_large' ||
    'ASSIST_004' => AssistantFailureView(l.assistantChatErrRequest, crit, none),
    _ when _http5xx.hasMatch(code) => AssistantFailureView(
      l.assistantChatErrCut,
      crit,
      retry,
    ),
    _ => AssistantFailureView(l.assistantErrUnknown, crit, none),
  };
}
