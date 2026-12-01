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
import 'package:groo_damda_app/shared/ds/progress_circle/p_progress_circle.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';
import 'package:groo_damda_app/shared/ui/confirm_fail_snackbar.dart';

/// 담다 챗봇 시트를 띄운다(디자인 "정해진 화면" 폰 — 전체 탭 줄 → Bottom Sheet 높이 90%).
///
/// 높이는 시트 최대(화면의 90%)에 고정한다 — 스냅 높이 하나(손잡이를 누르거나 끌어내리면 닫힌다). 닫으면 흐르던 묻기도
/// 끊긴다(대화 상태가 버려지면서 취소).
Future<void> showAssistantChatSheet(BuildContext context) =>
    PBottomSheet.show<void>(
      context,
      snapPoints: const [kBottomSheetMaxHeightFactor],
      builder: (_) => const AssistantChatSheet(),
    );

/// 시트 안 — 본문 맨 위 버튼 줄([대화 목록] [새 대화] [이 대화 지우기] · 목록이면 [새 대화] [전부 지우기]) + 대화 또는 목록.
/// 목록 ↔ 대화는 줄 누르기 · [대화 목록] 으로 오간다(← 없음).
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

  /// 새 답 · 진행이 생기면 입력까지 보이게 본문을 끝으로 내린다.
  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = PBottomSheet.maybeOf(context)?.bodyController;
      if (c == null || !c.hasClients) return;
      final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (reduce) {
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
        message: assistantErrorText(l, e),
        tone: PSnackbarTone.critical,
      );
      return false;
    } finally {
      ref.invalidate(assistantStatusProvider);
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
      if (prev?.turns.length != next.turns.length ||
          prev?.pending != next.pending ||
          prev?.failure != next.failure) {
        _scrollToEnd();
      }
    });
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

    return PBottomSheetContent(
      title: l.assistantName,
      closeLabel: l.actionClose,
      flushBody: true,
      body: Column(
        key: const ValueKey('assistant-sheet-body'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: PSpacing.x5,
        children: [
          Padding(padding: _gutter, child: top),
          content,
        ],
      ),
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
        return PCallout(
          key: const ValueKey('assistant-status-error'),
          tone: PCalloutTone.critical,
          description: e is ApiException && e.code == 'NETWORK'
              ? l.assistantErrNetwork
              : l.assistantSettingsLoadError,
          actions: [
            PButton(
              label: l.actionRetry,
              variant: PButtonVariant.neutralOutline,
              size: PButtonSize.small,
              onPressed: () => ref.invalidate(assistantStatusProvider),
            ),
          ],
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
      input: _input,
      inputFocus: _inputFocus,
      dailyLimit: s.dailyCostLimit,
      maskNote: ref.watch(anyHiddenProvider),
      onSend: () => _send(s),
      onExample: (text) {
        _input.text = text;
        _inputFocus.requestFocus();
      },
      onRetry: () => _chat.retry(),
      onReKey: () => _openKey(replace: true),
      onSettings: _openSettings,
      onNewChat: _newChat,
      onContinueNew: () => _chat.continueInNew(),
      onReload: () {
        final id = chat.conversation;
        if (id != null) unawaited(_chat.open(id));
      },
    );
  }
}
