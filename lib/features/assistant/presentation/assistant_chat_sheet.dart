import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_chat_providers.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_providers.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_status.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_chat_view.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_consent_sheet.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_error_text.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_history_view.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_key_sheet.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/callout/p_callout.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/progress_circle/p_progress_circle.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';
import 'package:groo_damda_app/shared/ui/confirm_fail_snackbar.dart';

/// 담다 챗봇 시트를 띄운다(디자인 "정해진 화면" 폰 — 전체 탭 줄 → Bottom Sheet 높이 90%).
///
/// 높이는 시트 최대(화면의 90%)에 고정한다 — 스냅 높이 하나(손잡이를 누르거나 끌어내리면 닫힌다). 닫으면 흐르던 묻기도
/// 끊긴다(대화 상태가 버려지면서 취소). 고정 높이 시트라 본문이 남는 자리를 채우고, 바닥 줄(입력 줄)은 대화가 짧아도 시트
/// 바닥에 선다.
Future<void> showAssistantChatSheet(BuildContext context) =>
    PBottomSheet.show<void>(
      context,
      snapPoints: const [kBottomSheetMaxHeightFactor],
      builder: (_) => const AssistantChatSheet(),
    );

/// 시트 안 — 본문 맨 위 버튼 줄([대화 목록] [새 대화] [이 대화 지우기] · 목록이면 [새 대화] [전부 지우기]) + 대화 또는 목록.
/// 목록 ↔ 대화는 줄 누르기 · [대화 목록] 으로 오간다(← 없음).
///
/// 입력 줄은 시트 바닥에 고정한다(2026-12-01 사용자 결정 — 채팅 앱처럼). 시트의 바닥 줄(`footerRow`)에 두어 안전 영역 ·
/// 키보드 위에 서고, 버튼 줄 · 대화만 본문 안에서 스크롤된다. 새 질문 · 진행 · 답 · 실패 · 지난 대화 열기 때 본문을 맨 아래로.
class AssistantChatSheet extends ConsumerStatefulWidget {
  const AssistantChatSheet({super.key});

  @override
  ConsumerState<AssistantChatSheet> createState() => _AssistantChatSheetState();
}

class _AssistantChatSheetState extends ConsumerState<AssistantChatSheet> {
  final _input = TextEditingController();
  final _inputFocus = FocusNode(debugLabel: 'assistant-input');
  bool _history = false;
  bool _working = false;

  /// 지난 프레임의 키보드 높이 — 올라오는 동안 본문을 맨 아래에 붙여 둔다.
  double _keyboard = 0;

  /// 본문(대화) 스크롤의 마지막 모양 — 바닥 줄이 자라 본문이 줄 때 맨 아래에 있었는지 본다.
  ScrollMetrics? _bodyMetrics;

  static const _gutter = EdgeInsets.symmetric(
    horizontal: PSpacing.globalGutter,
  );

  @override
  void initState() {
    super.initState();
    ref.read(assistantChatProvider.notifier).onRequeue = _requeue;
    _inputFocus.addListener(() {
      if (_inputFocus.hasFocus) _scrollToEnd();
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  AssistantChatController get _chat => ref.read(assistantChatProvider.notifier);

  /// 새 질문 · 진행 · 답 · 실패가 생기면 방금 것이 보이게 본문(대화)을 맨 아래로 내린다. 입력 줄은 바닥에 고정이라
  /// 늘 보인다. [jump] 면 움직임 없이 — 지난 대화를 열 때 · 키보드가 올라올 때.
  void _scrollToEnd({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = PBottomSheet.maybeOf(context)?.bodyController;
      if (c == null || !c.hasClients) return;
      final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (jump || reduce) {
        c.jumpTo(c.position.maxScrollExtent);
      } else {
        c.animateTo(
          c.position.maxScrollExtent,
          duration: PDuration.d6,
          curve: PEasing.easing,
        );
      }
    });
  }

  /// 본문 스크롤의 알림만 고른다 — 입력 칸(Textarea) 안의 스크롤도 같은 길로 올라온다.
  bool _isBody(BuildContext? from) {
    final c = PBottomSheet.maybeOf(context)?.bodyController;
    if (c == null || !c.hasClients || from == null) return false;
    return c.positions.any((p) => p.context.notificationContext == from);
  }

  /// 입력 칸이 여러 줄로 자라거나 키보드가 올라와 본문이 줄면 — 맨 아래를 보고 있었으면 그대로 맨 아래에 둔다.
  bool _onBodyNotification(Notification n) {
    if (n is ScrollNotification && _isBody(n.context)) {
      _bodyMetrics = n.metrics;
    } else if (n is ScrollMetricsNotification && _isBody(n.context)) {
      final prev = _bodyMetrics;
      _bodyMetrics = n.metrics;
      if (prev != null &&
          n.metrics.viewportDimension < prev.viewportDimension &&
          prev.extentAfter < 1) {
        _scrollToEnd(jump: true);
      }
    }
    return false;
  }

  /// 묻기 전 거절(요금 없음) — 질문을 칸으로 되돌리고 알맞은 길로 보낸다.
  void _requeue(String question, String code) {
    if (!mounted) return;
    _input.text = question;
    ref.invalidate(assistantStatusProvider);
    if (code == 'ASSIST_012') {
      final s = ref.read(assistantStatusProvider).value;
      unawaited(
        _agree(s?.dailyCostLimit ?? kAssistantDefaultLimit, again: true),
      );
    }
  }

  /// 동의 알림 한 장 → `PUT settings {consent}`(꺼져 있었으면 `{enabled, consent}`). 동의했으면 true.
  Future<bool> _agree(String dailyLimit, {required bool again}) async {
    final onScreen = onScreenOf(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final l = AppLocalizations.of(context);
    final snack = PSnackbar.maybeOf(context);
    final agreed = await showAssistantConsentSheet(
      context,
      dailyLimit: dailyLimit,
      again: again,
    );
    if (!agreed || !mounted) return false;
    setState(() => _working = true);
    try {
      final repo = await ref.read(assistantSettingsRepositoryProvider.future);
      await repo.updateSettings(enabled: again ? null : true, consent: true);
      return true;
    } catch (e) {
      snack?.show(
        message: assistantErrorText(
          l,
          e,
          action: again ? AssistantAction.consent : AssistantAction.turnOn,
          left: !onScreen(),
        ),
        tone: PSnackbarTone.critical,
      );
      return false;
    } finally {
      container.invalidate(assistantStatusProvider);
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _send(AssistantStatus status) async {
    final q = _input.text.trim();
    if (q.isEmpty || _chat.busy) return;
    // 동의가 없거나 낮은 판이면 묻기 전에 알림 한 장(문서 §2)
    if (status.consentRequired) {
      final ok = await _agree(status.dailyCostLimit, again: status.enabled);
      if (!ok || !mounted) return;
    }
    _input.clear();
    _scrollToEnd();
    await _chat.ask(q);
    _scrollToEnd();
  }

  Future<void> _openKey({required bool replace}) async {
    ref.invalidate(assistantStatusProvider);
    await showAssistantKeySheet(context, replace: replace);
  }

  void _openSettings() {
    final router = GoRouter.maybeOf(context);
    PBottomSheet.maybeOf(context)?.close();
    router?.push('/settings');
  }

  void _newChat() {
    _chat.newChat();
    setState(() => _history = false);
  }

  Future<void> _deleteThis(String conversation) async {
    final l = AppLocalizations.of(context);
    final snack = PSnackbar.maybeOf(context);
    final container = ProviderScope.containerOf(context, listen: false);
    Future<void> request() async {
      final repo = await container.read(assistantChatRepositoryProvider.future);
      await repo.deleteConversation(conversation);
    }

    void done() {
      container.invalidate(assistantHistoryProvider);
      if (mounted) _newChat();
      snack?.show(message: l.assistantHistoryDeleted);
    }

    final ok = await askConfirmThenRequest(
      context,
      title: l.assistantHistoryDeleteTitle,
      description: l.assistantHistoryDeleteDesc,
      actionLabel: l.assistantHistoryDelete,
      cancelLabel: l.assistantHistoryCancel,
      request: request,
      failedMessage: l.assistantHistoryDeleteFailed,
      retryLabel: l.actionRetry,
      onRetried: done,
      kind: WriteKind.delete,
      onUnconfirmed: () => container.invalidate(assistantHistoryProvider),
    );
    if (ok) done();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final chat = ref.watch(assistantChatProvider);
    ref.listen(assistantChatProvider, (prev, next) {
      // 지난 대화를 다 받았으면 가장 최근 턴(맨 아래)에서 시작한다
      if (prev?.loading == true && !next.loading) {
        _scrollToEnd(jump: true);
      } else if (prev?.turns.length != next.turns.length ||
          prev?.pending != next.pending ||
          prev?.failure != next.failure) {
        _scrollToEnd();
      }
      // 하루 상한 거절 — 상한은 다른 기기(웹 · 설정)에서 바뀌었을 수 있다. 상태를 다시 받아 안내의 금액을 서버 값과 맞춘다
      final code = next.failure?.code;
      if (prev?.failure != next.failure &&
          (code == 'daily_cost' || code == 'daily_calls')) {
        ref.invalidate(assistantStatusProvider);
      }
    });
    // 키보드가 올라오는 동안 본문이 줄어든다 — 입력 중이면 대화의 맨 아래를 붙여 둔다
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    if (keyboard != _keyboard) {
      if (keyboard > _keyboard && _inputFocus.hasFocus) {
        _scrollToEnd(jump: true);
      }
      _keyboard = keyboard;
    }
    final status = ref.watch(assistantStatusProvider);
    final historyItems = _history
        ? ref.watch(assistantHistoryProvider).value?.items
        : null;

    final top = Wrap(
      key: const ValueKey('assistant-top-row'),
      spacing: PSpacing.x2,
      runSpacing: PSpacing.x2,
      children: [
        if (!_history)
          PButton(
            key: const ValueKey('assistant-open-history'),
            label: l.assistantChatHistory,
            variant: PButtonVariant.neutralWeak,
            size: PButtonSize.small,
            onPressed: () => setState(() => _history = true),
          ),
        PButton(
          key: const ValueKey('assistant-new-chat'),
          label: l.assistantChatNewChat,
          variant: PButtonVariant.neutralWeak,
          size: PButtonSize.small,
          onPressed: _newChat,
        ),
        if (_history && (historyItems?.isNotEmpty ?? false))
          PButton(
            key: const ValueKey('assistant-delete-all'),
            label: l.assistantHistoryDeleteAll,
            variant: PButtonVariant.ghost,
            ghostColor: PButtonGhostColor.critical,
            size: PButtonSize.small,
            onPressed: () => confirmDeleteAllConversations(context),
          ),
        if (!_history && chat.conversation != null && !chat.loading)
          PButton(
            key: const ValueKey('assistant-delete-this'),
            label: l.assistantChatDeleteThis,
            variant: PButtonVariant.ghost,
            ghostColor: PButtonGhostColor.critical,
            size: PButtonSize.small,
            onPressed: () => _deleteThis(chat.conversation!),
          ),
      ],
    );

    final Widget content;
    if (_history) {
      content = AssistantHistoryView(
        onOpen: (id) {
          setState(() => _history = false);
          unawaited(_chat.open(id));
        },
      );
    } else {
      content = Padding(padding: _gutter, child: _chatContent(l, chat, status));
    }

    final footer = _history ? null : _footer(chat, status.value);

    final sheet = PBottomSheetContent(
      title: l.assistantName,
      closeLabel: l.actionClose,
      flushBody: true,
      body: Padding(
        // 바닥 위 12(시트 본문 아래 안쪽 4 + 바닥 줄 위 8 — bottom-sheet.yaml body.paddingBottomAboveFooter · footer.paddingTop)와
        // 합쳐 대화 ↔ 입력 줄 20(턴 사이와 같은 conv gap). 끝 줄 초점 고리 자리는 시트 본문 아래 안쪽 4 가 맡는다
        padding: EdgeInsets.only(
          bottom: footer == null ? 0 : PSpacing.x5 - PSpacing.x3,
        ),
        child: Column(
          key: const ValueKey('assistant-sheet-body'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: PSpacing.x5,
          children: [
            Padding(padding: _gutter, child: top),
            content,
          ],
        ),
      ),
      footerRow: footer,
    );
    return NotificationListener<Notification>(
      onNotification: _onBodyNotification,
      child: sheet,
    );
  }

  /// 시트 바닥 줄 — 대화를 쓸 수 있을 때만(꺼짐 · 키 없음 · 불러오는 중 · 불러오기 실패면 없다).
  Widget? _footer(AssistantChatState chat, AssistantStatus? s) {
    if (s == null || !s.available || !s.enabled || !s.keyRegistered) {
      return null;
    }
    if (chat.loading || chat.loadError != null) return null;
    return AssistantChatFooter(
      key: const ValueKey('assistant-footer'),
      state: chat,
      input: _input,
      inputFocus: _inputFocus,
      onSend: () => _send(s),
      onContinueNew: () => _chat.continueInNew(),
    );
  }

  Widget _chatContent(
    AppLocalizations l,
    AssistantChatState chat,
    AsyncValue<AssistantStatus> async,
  ) {
    final s = async.value;
    if (s == null) {
      if (async.hasError && !async.isLoading) {
        final e = async.error;
        return PKeepFocusWhenGone(
          child: PCallout(
            key: const ValueKey('assistant-status-error'),
            tone: PCalloutTone.critical,
            description: e is ApiException && e.code == 'NETWORK'
                ? networkErrorText(l)
                : l.assistantSettingsLoadError,
            actions: [
              PButton(
                label: l.actionRetry,
                variant: PButtonVariant.neutralOutline,
                size: PButtonSize.small,
                onPressed: () => ref.invalidate(assistantStatusProvider),
              ),
            ],
          ),
        );
      }
      return Center(
        child: PProgressCircle(
          size: PProgressCircleSize.s24,
          semanticsLabel: l.assistantChatLoading,
        ),
      );
    }
    if (!s.available) {
      return PResultSection(
        key: const ValueKey('assistant-unavailable'),
        kind: PResultKind.failure,
        size: PResultSize.medium,
        placement: PResultPlacement.card,
        title: l.assistantErrAssist001,
      );
    }
    if (!s.enabled) {
      return PResultSection(
        key: const ValueKey('assistant-off'),
        size: PResultSize.medium,
        placement: PResultPlacement.card,
        icon: LucideIcons.messageCircleOff300,
        title: l.assistantChatOffTitle,
        description: l.assistantChatOffDesc,
        primaryAction: PResultAction(
          label: l.assistantChatOffAction,
          loading: _working,
          onPressed: _working
              ? null
              : () => _agree(s.dailyCostLimit, again: false),
        ),
      );
    }
    if (!s.keyRegistered) {
      return PResultSection(
        key: const ValueKey('assistant-no-key'),
        size: PResultSize.medium,
        placement: PResultPlacement.card,
        icon: LucideIcons.keyRound300,
        title: l.assistantChatNoKeyTitle,
        description: l.assistantChatNoKeyDesc,
        primaryAction: PResultAction(
          label: l.assistantKeyAdd,
          onPressed: () => _openKey(replace: false),
        ),
      );
    }
    return AssistantChatView(
      state: chat,
      dailyLimit: s.dailyCostLimit,
      maskNote: ref.watch(anyHiddenProvider),
      onExample: (text) {
        _input.text = text;
        _inputFocus.requestFocus();
      },
      onRetry: () => _chat.retry(),
      onReKey: () => _openKey(replace: true),
      onSettings: _openSettings,
      onNewChat: _newChat,
      onReload: () {
        final id = chat.conversation;
        if (id != null) unawaited(_chat.open(id));
      },
    );
  }
}
