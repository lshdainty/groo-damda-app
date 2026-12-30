import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_chat_providers.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_chat.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/callout/p_callout.dart';
import 'package:groo_damda_app/shared/ds/infinite_list/p_infinite_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/progress_circle/p_progress_circle.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/ds/swipe_actions/p_swipe_actions.dart';
import 'package:groo_damda_app/shared/ds/text/p_text.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';
import 'package:groo_damda_app/shared/ui/confirm_fail_snackbar.dart';
import 'package:groo_damda_app/shared/ds/text/meta_separator.dart';

/// 줄의 설명 — "오늘 · 2번 물음 · 보기만"(디자인 "대화 목록"). 시각은 `[UTC]` 를 기기 시각으로 읽는다.
String assistantHistoryDetail(
  AppLocalizations l,
  AssistantConversationSummary c, {
  DateTime? now,
}) {
  final at = parseServerUtc(c.lastTurnAt);
  final today = now ?? DateTime.now();
  final String? day;
  if (at == null) {
    day = null;
  } else if (at.year == today.year &&
      at.month == today.month &&
      at.day == today.day) {
    day = l.assistantHistoryToday;
  } else if (at.year == today.year) {
    day = monthDay(at);
  } else {
    day = fullDate(at);
  }
  return [
    ?day,
    l.assistantHistoryTurns(c.turnCount),
    if (c.closed) l.assistantHistoryClosed,
  ].join(metaSeparator);
}

/// 대화 목록 — 최근 순. 줄을 누르면 그 대화가 열리고, 밀면 [지우기](확인 뒤). 맨 아래 보관 안내.
class AssistantHistoryView extends ConsumerWidget {
  const AssistantHistoryView({super.key, required this.onOpen});

  final ValueChanged<String> onOpen;

  static const _gutter = EdgeInsets.symmetric(
    horizontal: PSpacing.globalGutter,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final async = ref.watch(assistantHistoryProvider);
    final h = async.value;
    if (h == null) {
      if (async.hasError && !async.isLoading) {
        return Padding(
          padding: _gutter,
          child: PKeepFocusWhenGone(
            child: PCallout(
              key: const ValueKey('assistant-history-error'),
              tone: PCalloutTone.critical,
              description: l.assistantHistoryLoadError,
              actions: [
                PButton(
                  label: l.assistantChatRetryLoad,
                  variant: PButtonVariant.neutralOutline,
                  size: PButtonSize.small,
                  onPressed: () => ref.invalidate(assistantHistoryProvider),
                ),
              ],
            ),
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
    final c = context.colors;
    return Column(
      key: const ValueKey('assistant-history'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PSpacing.x3,
      children: [
        if (h.items.isEmpty)
          PResultSection(
            key: const ValueKey('assistant-history-empty'),
            size: PResultSize.medium,
            placement: PResultPlacement.card,
            icon: LucideIcons.messagesSquare300,
            title: l.assistantHistoryEmpty,
          )
        else
          PList(
            semanticLabel: l.assistantChatHistory,
            children: [
              for (final item in h.items)
                PSwipeActions(
                  key: ValueKey('assistant-history-${item.id}'),
                  rowLabel: item.title,
                  actions: [
                    PSwipeAction(
                      label: l.assistantHistoryDelete,
                      kind: PSwipeActionKind.destructive,
                      icon: LucideIcons.trash2,
                      onSelect: () =>
                          confirmDeleteConversation(context, id: item.id),
                    ),
                  ],
                  child: PListButtonItem(
                    title: item.title,
                    detail: assistantHistoryDetail(l, item),
                    onTap: () => onOpen(item.id),
                  ),
                ),
            ],
          ),
        // 다음 쪽 — 시트 안 긴 목록은 폭과 상관없이 끝없이 불러온다(pagination.md "끝없이 불러오기" · "더 보기" 버튼을 두지 않는다,
        // groo-design#343 · #346).
        // 300 안으로 오면 받고, 못 받으면 목록 끝이 글 + 다시 시도(연결 없음이면 연결 문장을 잇고 망이 돌아오면 그 쪽만 저절로)
        if (h.hasNext)
          h.moreFailed
              ? PInfiniteListEnd(
                  status: PInfiniteListStatus.error,
                  retrying: h.loadingMore,
                  onRetry: ref.read(assistantHistoryProvider.notifier).loadMore,
                )
              : PInfiniteListEnd(
                  status: PInfiniteListStatus.loading,
                  onReachEnd: ref
                      .read(assistantHistoryProvider.notifier)
                      .loadMore,
                ),
        Padding(
          padding: _gutter,
          child: PText(
            l.assistantHistoryRetention,
            style: PTypography.t3.copyWith(color: c.fgNeutralSubtle),
          ),
        ),
      ],
    );
  }
}

/// 대화 하나 지우기 — 확인 창(되살릴 수 없다) 뒤에 지우고 목록을 다시 받는다. 지웠으면 true.
Future<bool> confirmDeleteConversation(
  BuildContext context, {
  required String id,
}) async {
  final l = AppLocalizations.of(context);
  final snack = PSnackbar.maybeOf(context);
  final container = ProviderScope.containerOf(context, listen: false);
  Future<void> request() =>
      container.read(assistantHistoryProvider.notifier).delete(id);
  void done() => snack?.show(message: l.assistantHistoryDeleted);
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
  return ok;
}

/// 대화 전부 지우기 — 확인 창 뒤. 지웠으면 true. 실패한 띠의 [다시 시도] 는 전체 지우기를 다시 부르지 않고, 누를 때 보이던
/// 대화까지만 지운다([AssistantShownConversations] — 그 뒤 시작한 대화를 묻지 않고 지우지 않게).
Future<bool> confirmDeleteAllConversations(BuildContext context) async {
  final l = AppLocalizations.of(context);
  final snack = PSnackbar.maybeOf(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final shown = AssistantShownConversations.capture(container);
  Future<void> request() =>
      container.read(assistantHistoryProvider.notifier).deleteAll();
  void done() => snack?.show(message: l.assistantHistoryDeletedAll);
  var retried = AssistantShownDeleted.nothing;
  final ok = await askConfirmThenRequest(
    context,
    title: l.assistantHistoryDeleteAllTitle,
    description: l.assistantHistoryDeleteDesc,
    actionLabel: l.assistantHistoryDeleteAll,
    cancelLabel: l.assistantHistoryCancel,
    request: request,
    retry: () async => retried = await shown.delete(),
    failedMessage: l.assistantHistoryDeleteFailed,
    retryLabel: l.actionRetry,
    onRetried: () => switch (retried) {
      AssistantShownDeleted.nothing => null,
      AssistantShownDeleted.all => done(),
      AssistantShownDeleted.keptSome => snack?.show(
        message: l.assistantHistoryDeleted,
      ),
    },
    kind: WriteKind.delete,
    onUnconfirmed: () => container.invalidate(assistantHistoryProvider),
  );
  if (ok) done();
  return ok;
}
