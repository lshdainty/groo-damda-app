/// 담다 챗봇 대화 — 묻기 흐름의 이벤트 · 대화 이력(백엔드 `docs/assistant-api.md` §3 ~ §5).
///
/// **기기에 남기지 않는다** — 질문 · 답 · 대화 표시는 이 값들(메모리)에만 있다. prefs · 보안 저장소 · 로그에 쓰지 않는다.
/// 대화 표시(`conversation`)는 백엔드가 준 불투명 값이다 — 읽거나 만들지 않고 받은 그대로 다음 턴에 보낸다.
library;

/// 진행 단계 — 닫힌 일곱(§4). 모르는 단계는 [think] 로 읽는다(디자인 "모르는 단계는 생각하는 중").
enum AssistantStep {
  check('check'),
  think('think'),
  docs('docs'),
  myData('my_data'),
  tool('tool'),
  write('write'),
  review('review');

  const AssistantStep(this.wire);
  final String wire;

  static AssistantStep fromWire(Object? raw) {
    for (final s in values) {
      if (s.wire == raw) return s;
    }
    return think;
  }
}

/// 근거 한 줄(§3 `sources`) — 답 글의 `[n]` 이 가리키는 글. 글로만 그린다(누를 수 없다 · 링크 없음).
class AssistantSource {
  const AssistantSource({required this.n, required this.title, this.from = ''});

  /// 1 ~ 99 — 답 글의 `[n]`.
  final int n;

  /// 1 ~ 80자.
  final String title;

  /// 출처 이름 — 0 ~ 40자, 빈 글일 수 있다.
  final String from;

  @override
  bool operator ==(Object other) =>
      other is AssistantSource &&
      other.n == n &&
      other.title == title &&
      other.from == from;

  @override
  int get hashCode => Object.hash(n, title, from);
}

/// 근거 목록의 최대 줄 수(§3).
const int kAssistantMaxSources = 10;

/// 받은 `sources` 를 다시 본다 — 배열이 아니면 빈 목록. 줄마다 `n` 이 1 ~ 99 정수 · `title` 이 비지 않은 글 ·
/// `from` 이 글(없으면 빈 글)일 때만 받고, 낯선 칸은 버린다. 10줄까지. 칸이 없는 옛 응답도 빈 목록이다.
List<AssistantSource> parseAssistantSources(Object? raw) {
  if (raw is! List) return const [];
  final out = <AssistantSource>[];
  for (final e in raw) {
    if (out.length >= kAssistantMaxSources) break;
    if (e is! Map) continue;
    final n = e['n'];
    final title = e['title'];
    final from = e['from'];
    if (n is! int || n < 1 || n > 99) continue;
    if (title is! String || title.trim().isEmpty) continue;
    if (from != null && from is! String) continue;
    out.add(AssistantSource(n: n, title: title, from: (from as String?) ?? ''));
  }
  return List.unmodifiable(out);
}

/// 답 — 판정 뒤의 글 그대로(§4 `answer`).
class AssistantAnswer {
  const AssistantAnswer({
    required this.answer,
    required this.outcome,
    required this.conversation,
    this.sources = const [],
  });

  final String answer;

  /// 닫힌 묶음 — answered · blocked · refused · empty · limit · error · cancelled.
  final String outcome;

  /// 다음 턴에 그대로 보낼 대화 표시. 없으면 null(다음 턴은 새 대화).
  final String? conversation;

  /// 근거 목록 — answered 가 아니면 빈 목록.
  final List<AssistantSource> sources;

  factory AssistantAnswer.fromJson(Map<String, dynamic> j) => AssistantAnswer(
    answer: (j['answer'] as String?) ?? '',
    outcome: (j['outcome'] as String?) ?? 'answered',
    conversation: j['conversation'] as String?,
    sources: parseAssistantSources(j['sources']),
  );
}

/// 흘려보내기 이벤트 넷(§4). keep-alive 주석은 이벤트가 아니다(멈춤 시계만 되감는다).
sealed class AssistantStreamEvent {
  const AssistantStreamEvent();
}

final class AssistantProgressEvent extends AssistantStreamEvent {
  const AssistantProgressEvent(this.step);
  final AssistantStep step;
}

final class AssistantAnswerEvent extends AssistantStreamEvent {
  const AssistantAnswerEvent(this.answer);
  final AssistantAnswer answer;
}

final class AssistantDoneEvent extends AssistantStreamEvent {
  const AssistantDoneEvent();
}

/// 시작 뒤 실패 — `error {"error": 코드}`. 서버 `message` 는 담지 않는다(화면은 코드로 문장을 고른다).
final class AssistantErrorEvent extends AssistantStreamEvent {
  const AssistantErrorEvent(this.code);
  final String code;
}

/// 답이 온 턴 하나(이력 · 지금 대화가 같은 모양).
class AssistantTurn {
  const AssistantTurn({
    required this.question,
    required this.answer,
    required this.outcome,
    this.sources = const [],
  });

  final String question;
  final String answer;
  final String outcome;
  final List<AssistantSource> sources;

  /// 판정이 막은 답(정해 둔 거절 문장) — `blocked` · `refused` 만 흐린 글로 그린다. 그 밖(limit · error · cancelled …)은 보통 글.
  bool get blocked => outcome == 'blocked' || outcome == 'refused';

  factory AssistantTurn.fromJson(Map<String, dynamic> j) => AssistantTurn(
    question: (j['question'] as String?) ?? '',
    answer: (j['answer'] as String?) ?? '',
    outcome: (j['outcome'] as String?) ?? 'answered',
    sources: parseAssistantSources(j['sources']),
  );
}

/// 대화 목록의 한 줄(§5).
class AssistantConversationSummary {
  const AssistantConversationSummary({
    required this.id,
    required this.title,
    required this.turnCount,
    required this.closed,
    this.lastTurnAt,
  });

  final String id;
  final String title;
  final int turnCount;

  /// `[UTC]` 시각 글자 — `parseServerUtc` 로 읽는다.
  final String? lastTurnAt;
  final bool closed;

  factory AssistantConversationSummary.fromJson(Map<String, dynamic> j) =>
      AssistantConversationSummary(
        id: j['id'] as String,
        title: (j['title'] as String?) ?? '',
        turnCount: (j['turnCount'] as num?)?.toInt() ?? 0,
        lastTurnAt: j['lastTurnAt'] as String?,
        closed: (j['closed'] as bool?) ?? false,
      );
}

/// 목록 한 쪽 — 담다 공통 쪽 모양 `{content, meta}`.
class AssistantConversationPage {
  const AssistantConversationPage({
    required this.items,
    required this.page,
    required this.totalPages,
  });

  final List<AssistantConversationSummary> items;
  final int page;
  final int totalPages;

  bool get hasNext => page + 1 < totalPages;

  factory AssistantConversationPage.fromJson(Map<String, dynamic> j) {
    final meta = (j['meta'] as Map<String, dynamic>?) ?? const {};
    return AssistantConversationPage(
      items: [
        for (final e in (j['content'] as List?) ?? const [])
          AssistantConversationSummary.fromJson(e as Map<String, dynamic>),
      ],
      page: (meta['page'] as num?)?.toInt() ?? 0,
      totalPages: (meta['totalPages'] as num?)?.toInt() ?? 0,
    );
  }
}

/// 대화 하나(§5).
class AssistantConversation {
  const AssistantConversation({
    required this.id,
    required this.title,
    required this.closed,
    required this.canContinue,
    required this.turns,
  });

  final String id;
  final String title;
  final bool closed;

  /// 거짓이면 처음부터 닫힌 대화로 그린다(어림 — 참이어도 묻는 순간 `ASSIST_013` 일 수 있다).
  final bool canContinue;
  final List<AssistantTurn> turns;

  factory AssistantConversation.fromJson(Map<String, dynamic> j) =>
      AssistantConversation(
        id: j['id'] as String,
        title: (j['title'] as String?) ?? '',
        closed: (j['closed'] as bool?) ?? false,
        canContinue: (j['canContinue'] as bool?) ?? false,
        turns: [
          for (final t in (j['turns'] as List?) ?? const [])
            AssistantTurn.fromJson(t as Map<String, dynamic>),
        ],
      );
}

/// 한 대화에서 물을 수 있는 턴 수(§3 — 20턴이면 닫힌다).
const int kAssistantMaxTurns = 20;

/// 질문 글자 수 상한(디자인 입력 줄 "0/500").
const int kAssistantQuestionMax = 500;

/// 흘려보내기 멈춤 시계 — 이 동안 아무것도 오지 않으면(keep-alive 포함) 끊는다(§4).
const Duration kAssistantStallTimeout = Duration(seconds: 25);
