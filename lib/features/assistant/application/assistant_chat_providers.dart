/// 담다 챗봇 대화 · 대화 목록 providers(13-④-b).
///
/// 둘 다 autoDispose 다 — 시트가 열려 있는 동안만 살고, 닫히면 버린다(keepAlive 가 아니라 `keep_alive_refresh` 에 올리지
/// 않는다). 대화가 버려지면 흐르던 묻기도 끊는다(시트를 닫으면 취소). **질문 · 답은 이 메모리에만 있다** — 기기 저장소 ·
/// 로그에 쓰지 않는다.
library;

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_chat_repository.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_chat.dart';

final assistantChatRepositoryProvider = FutureProvider<AssistantChatRepository>(
  (ref) async {
    final dio = await ref.watch(dioProvider.future);
    return AssistantChatRepository(dio);
  },
);

/// 답을 기다리는 턴 — 질문과 지금 단계(아직 없으면 null).
class AssistantPending {
  const AssistantPending(this.question, {this.step});
  final String question;
  final AssistantStep? step;
}

/// 답이 오지 않은 턴 — 질문과 오류 코드(문서 §6). 화면이 코드로 문장 · 동작을 고른다.
class AssistantFailure {
  const AssistantFailure(this.question, this.code);
  final String question;
  final String code;
}

class AssistantChatState {
  const AssistantChatState({
    this.conversation,
    this.closed = false,
    this.turns = const [],
    this.pending,
    this.failure,
    this.loading = false,
    this.loadError,
  });

  /// 백엔드의 대화 표시 — 다음 턴에 그대로 보낸다. null 이면 새 대화.
  final String? conversation;

  /// 더 이을 수 없다(`ASSIST_013` · `canContinue: false`) — 입력 줄 자리에 [이 주제로 새 대화].
  final bool closed;
  final List<AssistantTurn> turns;
  final AssistantPending? pending;
  final AssistantFailure? failure;

  /// 목록에서 고른 대화를 받는 중.
  final bool loading;

  /// 대화를 받지 못했다 — 오류 코드.
  final String? loadError;

  bool get isEmpty =>
      turns.isEmpty && pending == null && failure == null && !loading;

  AssistantChatState copyWith({
    String? conversation,
    bool? closed,
    List<AssistantTurn>? turns,
    AssistantPending? Function()? pending,
    AssistantFailure? Function()? failure,
  }) => AssistantChatState(
    conversation: conversation ?? this.conversation,
    closed: closed ?? this.closed,
    turns: turns ?? this.turns,
    pending: pending == null ? this.pending : pending(),
    failure: failure == null ? this.failure : failure(),
  );
}

/// 묻기 전에 시트로 넘겨야 하는 실패 — 질문은 입력 칸으로 되돌린다(모델을 부르기 전 거절이라 요금이 들지 않았다).
const Set<String> kAssistantRequeueCodes = {
  'ASSIST_003',
  'ASSIST_012',
  'key_missing',
};

final assistantChatProvider =
    NotifierProvider.autoDispose<AssistantChatController, AssistantChatState>(
      AssistantChatController.new,
    );

class AssistantChatController extends Notifier<AssistantChatState> {
  CancelToken? _token;
  StreamSubscription<AssistantStreamEvent>? _sub;
  Completer<void>? _done;

  /// 묻기가 끝날 때 부른다 — 질문을 입력 칸으로 되돌려야 하는 실패([kAssistantRequeueCodes])면 그 질문.
  void Function(String question, String code)? onRequeue;

  @override
  AssistantChatState build() {
    ref.onDispose(_cancel);
    return const AssistantChatState();
  }

  void _cancel() {
    _token?.cancel();
    _token = null;
    unawaited(_sub?.cancel());
    _sub = null;
    _finish();
  }

  void _finish() {
    final d = _done;
    _done = null;
    if (d != null && !d.isCompleted) d.complete();
  }

  bool get busy => state.pending != null;

  /// 묻는다. [fresh] 면 대화 표시 없이(새 대화로) 보낸다 — [이 주제로 새 대화].
  Future<void> ask(String question, {bool fresh = false}) async {
    if (busy) return;
    final q = question.trim();
    if (q.isEmpty) return;
    if (fresh) {
      state = const AssistantChatState();
    }
    final conversation = state.conversation;
    state = state.copyWith(
      pending: () => AssistantPending(q),
      failure: () => null,
    );
    final repo = await ref.read(assistantChatRepositoryProvider.future);
    if (!ref.mounted) return;
    final token = CancelToken();
    _token = token;
    final done = Completer<void>();
    _done = done;
    var answered = false;
    var failed = false;

    void fail(String code) {
      if (!ref.mounted || _token != token || failed) return;
      failed = true;
      if (kAssistantRequeueCodes.contains(code)) {
        state = state.copyWith(pending: () => null, failure: () => null);
        onRequeue?.call(q, code);
        return;
      }
      state = state.copyWith(
        pending: () => null,
        failure: () => AssistantFailure(q, code),
        closed: code == 'ASSIST_013' ? true : null,
      );
    }

    _sub = repo
        .ask(question: q, conversation: conversation, cancelToken: token)
        .listen(
          (event) {
            if (!ref.mounted || _token != token) return;
            switch (event) {
              case AssistantProgressEvent(:final step):
                if (!answered) {
                  state = state.copyWith(
                    pending: () => AssistantPending(q, step: step),
                  );
                }
              case AssistantAnswerEvent(:final answer):
                answered = true;
                state = AssistantChatState(
                  conversation: answer.conversation,
                  closed: state.closed,
                  turns: [
                    ...state.turns,
                    AssistantTurn(
                      question: q,
                      answer: answer.answer,
                      outcome: answer.outcome,
                      sources: answer.sources,
                    ),
                  ],
                );
                // 목록에 새 대화 · 턴이 생겼다
                ref.invalidate(assistantHistoryProvider);
              case AssistantDoneEvent():
                break;
              case AssistantErrorEvent(:final code):
                if (!answered) fail(code);
            }
          },
          onError: (Object e) {
            if (e is! AssistantAskCancelled && !answered) {
              fail(e is ApiException ? e.code : kAssistantCutCode);
            }
            if (_token == token) _token = null;
            if (_done == done) _finish();
          },
          onDone: () {
            // 답도 오류도 없이 끝난 흐름은 저장소가 이미 오류로 올린다 — 여기는 끝맺음만
            if (!answered) fail(kAssistantCutCode);
            if (_token == token) _token = null;
            if (_done == done) _finish();
          },
          cancelOnError: true,
        );
    await done.future;
  }

  /// [다시 묻기] — 사람이 누를 때만. 같은 대화로 같은 질문을 다시 보낸다.
  Future<void> retry() async {
    final f = state.failure;
    if (f == null || busy) return;
    await ask(f.question);
  }

  /// [이 주제로 새 대화] — 대화 표시 없이 보낸다. 답이 오지 않은 질문이 있으면 그 질문을, 없으면 빈 새 대화.
  Future<void> continueInNew() async {
    final f = state.failure;
    if (f != null) {
      await ask(f.question, fresh: true);
    } else {
      newChat();
    }
  }

  /// 새 대화 — 흐르던 묻기는 끊는다(답이 백엔드에 왔으면 그쪽에 남는다).
  void newChat() {
    _cancel();
    state = const AssistantChatState();
  }

  /// 목록에서 고른 대화를 연다.
  Future<void> open(String id) async {
    _cancel();
    state = const AssistantChatState(loading: true);
    try {
      final repo = await ref.read(assistantChatRepositoryProvider.future);
      final c = await repo.getConversation(id);
      if (!ref.mounted) return;
      state = AssistantChatState(
        conversation: c.id,
        closed: c.closed || !c.canContinue,
        turns: c.turns,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = AssistantChatState(
        conversation: id,
        loadError: e is ApiException ? e.code : 'UNKNOWN',
      );
    }
  }
}

/// 대화 목록 — 쪽을 이어 붙인다.
class AssistantHistory {
  const AssistantHistory({
    required this.items,
    required this.page,
    required this.hasNext,
    this.loadingMore = false,
    this.moreFailed = false,
  });

  final List<AssistantConversationSummary> items;
  final int page;
  final bool hasNext;

  /// 다음 쪽을 받는 중 — 못 받은 뒤 다시 받는 중이면 [moreFailed] 와 함께 참(목록 끝 retrying).
  final bool loadingMore;

  /// 다음 쪽을 못 받았다 — 목록 끝이 실패 꼴(글 + 다시 시도). 다시 받아 붙으면 풀린다.
  final bool moreFailed;
}

final assistantHistoryProvider =
    AsyncNotifierProvider.autoDispose<
      AssistantHistoryController,
      AssistantHistory
    >(AssistantHistoryController.new);

class AssistantHistoryController extends AsyncNotifier<AssistantHistory> {
  static const pageSize = 20;

  @override
  Future<AssistantHistory> build() async {
    final repo = await ref.watch(assistantChatRepositoryProvider.future);
    final p = await repo.listConversations(size: pageSize);
    return AssistantHistory(items: p.items, page: p.page, hasNext: p.hasNext);
  }

  /// 다음 쪽 — 목록 끝이 300 안으로 오거나 [다시 시도](누름 · 망 복귀로 저절로)일 때. 실패하면 받은 줄은 그대로 두고
  /// [AssistantHistory.moreFailed] 로 목록 끝이 알린다(스낵바 없음 — pagination.md "다음 쪽을 못 불러온 것은 목록 끝 자리에서만").
  /// 다시 받는 동안은 실패 꼴을 그대로 두고 단추에 로딩이다.
  Future<void> loadMore() async {
    final now = state.value;
    if (now == null || !now.hasNext || now.loadingMore) return;
    state = AsyncData(
      AssistantHistory(
        items: now.items,
        page: now.page,
        hasNext: now.hasNext,
        loadingMore: true,
        moreFailed: now.moreFailed,
      ),
    );
    try {
      final repo = await ref.read(assistantChatRepositoryProvider.future);
      final p = await repo.listConversations(
        page: now.page + 1,
        size: pageSize,
      );
      if (!ref.mounted) return;
      final seen = {for (final i in now.items) i.id};
      state = AsyncData(
        AssistantHistory(
          items: [...now.items, ...p.items.where((i) => !seen.contains(i.id))],
          page: p.page,
          hasNext: p.hasNext,
        ),
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = AsyncData(
        AssistantHistory(
          items: now.items,
          page: now.page,
          hasNext: now.hasNext,
          moreFailed: true,
        ),
      );
    }
  }

  /// 하나 지우기 — 성공하면 목록을 다시 받는다.
  Future<void> delete(String id) async {
    final repo = await ref.read(assistantChatRepositoryProvider.future);
    await repo.deleteConversation(id);
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> deleteAll() async {
    final repo = await ref.read(assistantChatRepositoryProvider.future);
    await repo.deleteAllConversations();
    if (ref.mounted) ref.invalidateSelf();
  }
}
