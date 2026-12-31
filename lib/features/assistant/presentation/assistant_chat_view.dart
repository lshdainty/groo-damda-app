import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_chat_providers.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_answer_blocks.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_chat.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_chat_failure.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/callout/p_callout.dart';
import 'package:groo_damda_app/shared/ds/chip/p_chip.dart';
import 'package:groo_damda_app/shared/ds/divider/p_divider.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/progress_circle/p_progress_circle.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/p_text.dart';
import 'package:groo_damda_app/shared/ds/textarea/p_textarea.dart';

/// 진행 단계 → 번역한 글(디자인 "진행 낱말 일곱").
String assistantStepText(AppLocalizations l, AssistantStep? step) =>
    switch (step ?? AssistantStep.think) {
      AssistantStep.check => l.assistantProgressCheck,
      AssistantStep.think => l.assistantProgressThink,
      AssistantStep.docs => l.assistantProgressDocs,
      AssistantStep.myData => l.assistantProgressMyData,
      AssistantStep.tool => l.assistantProgressTool,
      AssistantStep.write => l.assistantProgressWrite,
      AssistantStep.review => l.assistantProgressReview,
    };

/// 대화 본문 — 빈 대화 · 턴들 · 진행 · 실패. 말풍선 없이 흐름대로 쌓는다(시트 본문 안에서 스크롤된다).
///
/// 디자인 "정해진 화면" 폰 시트: 질문 t4 · 500, 답 article-note(14 / 22), 턴 사이 Divider, 진행 Progress Circle 24 + t3,
/// 실패 Callout + 본문 아래 Button neutralOutline small. 입력 줄(Field 글자 수 + Textarea + Button neutralSolid 아이콘)은
/// 2026-12-01 사용자 결정으로 대화 끝이 아니라 시트 바닥에 고정한다 — [AssistantChatFooter].
class AssistantChatView extends StatelessWidget {
  const AssistantChatView({
    super.key,
    required this.state,
    required this.dailyLimit,
    required this.maskNote,
    required this.onExample,
    required this.onRetry,
    required this.onReKey,
    required this.onSettings,
    required this.onNewChat,
    required this.onReload,
  });

  final AssistantChatState state;
  final String dailyLimit;

  /// 금액 가리기가 켜져 있다 — 맨 위에 "답에서는 금액을 가리지 않아요" 한 줄.
  final bool maskNote;
  final ValueChanged<String> onExample;
  final VoidCallback onRetry;
  final VoidCallback onReKey;
  final VoidCallback onSettings;
  final VoidCallback onNewChat;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = state;
    final children = <Widget>[
      if (maskNote)
        PCallout(
          key: const ValueKey('assistant-chat-mask-note'),
          tone: PCalloutTone.informative,
          description: l.assistantSettingsMaskNote,
        ),
    ];
    if (s.loading) {
      children.add(
        Center(
          key: const ValueKey('assistant-chat-loading'),
          child: PProgressCircle(
            size: PProgressCircleSize.s24,
            semanticsLabel: l.assistantChatLoading,
          ),
        ),
      );
      return _column(children);
    }
    if (s.loadError != null) {
      final notFound = s.loadError == 'unknown_conversation';
      children.add(
        PKeepFocusWhenGone(
          child: PCallout(
            key: const ValueKey('assistant-chat-load-error'),
            tone: notFound ? PCalloutTone.informative : PCalloutTone.critical,
            description: notFound
                ? l.assistantChatErrUnknownConversation
                : l.assistantChatLoadError,
            actions: [
              PButton(
                label: notFound
                    ? l.assistantChatNewChat
                    : l.assistantChatRetryLoad,
                variant: PButtonVariant.neutralOutline,
                size: PButtonSize.small,
                onPressed: notFound ? onNewChat : onReload,
              ),
            ],
          ),
        ),
      );
      return _column(children);
    }
    if (s.isEmpty) children.add(_Empty(onExample: onExample));
    for (var i = 0; i < s.turns.length; i++) {
      if (i > 0) children.add(const PDivider());
      final last =
          i == s.turns.length - 1 && s.pending == null && s.failure == null;
      children.add(
        _TurnBlock(
          key: ValueKey('assistant-turn-$i'),
          turn: s.turns[i],
          onNewChat: last && s.turns[i].blocked && !s.closed ? onNewChat : null,
        ),
      );
    }
    final pending = s.pending;
    final failure = s.failure;
    if (pending != null || failure != null) {
      if (s.turns.isNotEmpty) children.add(const PDivider());
      children.add(
        Column(
          key: const ValueKey('assistant-open-turn'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: PSpacing.x3,
          children: [
            _Question(pending?.question ?? failure!.question),
            if (pending != null)
              _Progress(text: assistantStepText(l, pending.step))
            else if (failure!.code != 'ASSIST_013')
              PKeepFocusWhenGone(
                child: _FailureCallout(
                  code: failure.code,
                  dailyLimit: dailyLimit,
                  onRetry: onRetry,
                  onReKey: onReKey,
                  onSettings: onSettings,
                  onNewChat: onNewChat,
                ),
              ),
          ],
        ),
      );
    }
    return _column(children);
  }

  // 턴 사이 20(디자인 conv gap) — 입력 줄은 시트 바닥([AssistantChatFooter])
  Widget _column(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: PSpacing.x5,
    children: children,
  );
}

/// 빈 대화 — 짧은 제목 + 설명 + Chip solid 셋. 칩은 칸만 채운다(보내지 않는다).
class _Empty extends StatelessWidget {
  const _Empty({required this.onExample});
  final ValueChanged<String> onExample;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final examples = [
      l.assistantChatExample1,
      l.assistantChatExample2,
      l.assistantChatExample3,
    ];
    return Padding(
      key: const ValueKey('assistant-chat-empty'),
      padding: const EdgeInsets.only(top: PSpacing.x6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: PSpacing.x2,
        children: [
          Semantics(
            header: true,
            child: PText(
              l.assistantChatEmptyTitle,
              style: PTypography.t6.copyWith(
                color: c.fgNeutral,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          PText(
            l.assistantChatEmptyDesc,
            style: PTypography.t4.copyWith(color: c.fgNeutralMuted),
          ),
          Padding(
            padding: const EdgeInsets.only(top: PSpacing.x3),
            child: Wrap(
              spacing: PSpacing.x2,
              runSpacing: PSpacing.x2,
              children: [
                for (final e in examples)
                  PChip(
                    label: e,
                    variant: PChipVariant.solid,
                    onPressed: () => onExample(e),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Question extends StatelessWidget {
  const _Question(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => PText(
    text,
    style: PTypography.t4.copyWith(
      color: context.colors.fgNeutral,
      fontWeight: FontWeight.w500,
    ),
  );
}

/// 답이 온 턴 — 질문 · 답 · [복사]. 막힌 답(거절 문장)은 흐린 글.
class _TurnBlock extends StatelessWidget {
  const _TurnBlock({super.key, required this.turn, this.onNewChat});
  final AssistantTurn turn;

  /// 마지막 턴이 막혔으면 [새 대화].
  final VoidCallback? onNewChat;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PSpacing.x3,
      children: [
        _Question(turn.question),
        AssistantAnswerText(turn.answer, muted: turn.blocked),
        if (turn.sources.isNotEmpty) AssistantSourcesText(turn.sources),
        Row(
          spacing: PSpacing.x2,
          children: [
            if (onNewChat != null)
              PButton(
                key: const ValueKey('assistant-blocked-new-chat'),
                label: l.assistantChatNewChat,
                variant: PButtonVariant.neutralWeak,
                size: PButtonSize.small,
                onPressed: onNewChat,
              )
            else
              PButton(
                label: l.assistantChatCopy,
                prefixIcon: LucideIcons.copy,
                variant: PButtonVariant.ghost,
                size: PButtonSize.small,
                flush: PButtonFlush.left,
                onPressed: () => _copy(context, turn.answer),
              ),
          ],
        ),
      ],
    );
  }

  static Future<void> _copy(BuildContext context, String text) async {
    final l = AppLocalizations.of(context);
    final snack = PSnackbar.maybeOf(context);
    try {
      await Clipboard.setData(ClipboardData(text: text));
      snack?.show(message: l.assistantChatCopied);
    } catch (_) {
      snack?.show(
        message: l.assistantChatCopyFailed,
        tone: PSnackbarTone.critical,
      );
    }
  }
}

/// 답 글 — 문단 · 글머리 · 굵게만(article-note 14 / 22). 주소를 링크로 만들지 않는다.
class AssistantAnswerText extends StatelessWidget {
  const AssistantAnswerText(this.text, {super.key, this.muted = false});
  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = PTypography.articleNote.copyWith(
      color: muted ? c.fgNeutralMuted : c.fgNeutral,
    );
    final bold = style.copyWith(fontWeight: FontWeight.w700);
    Widget rich(List<AnswerSpan> spans) => Text.rich(
      TextSpan(
        children: [
          for (final s in spans)
            TextSpan(text: keepAll(s.text), style: s.bold ? bold : null),
        ],
      ),
      style: style,
      semanticsLabel: spans.map((s) => s.text).join(),
    );
    return Column(
      key: const ValueKey('assistant-answer'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PSpacing.x2,
      children: [
        for (final b in parseAnswerBlocks(text))
          switch (b) {
            AnswerParagraph(:final spans) => rich(spans),
            AnswerBullets(:final items) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in items)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: PSpacing.x2,
                    children: [
                      ExcludeSemantics(child: Text('•', style: style)),
                      Expanded(child: rich(item)),
                    ],
                  ),
              ],
            ),
          },
      ],
    );
  }
}

/// 근거 줄(디자인 판 3 "정해진 화면" `.srcs`) — 이름 "근거"(t2 · 500 · subtle) 아래 보기만 하는 List 줄: 문서 아이콘 22 +
/// 제목 "[n] 제목" + 설명 `from`(비면 설명 없이). 줄 위아래 10 · 좌우 0(본문 여백 24 안), 이름 · 줄 사이 4.
/// **누를 수 없다** — 보기만 하는 줄([PListItem] — 눌림 · 포커스 · 버튼 의미가 없다). 링크를 만들지 않는다.
class AssistantSourcesText extends StatelessWidget {
  const AssistantSourcesText(this.sources, {super.key});
  final List<AssistantSource> sources;

  static String titleOf(AssistantSource s) => '[${s.n}] ${s.title}';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    return Column(
      key: const ValueKey('assistant-sources'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PSpacing.x1,
      children: [
        PText(
          l.assistantChatSources,
          style: PTypography.t2.copyWith(
            color: c.fgNeutralSubtle,
            fontWeight: FontWeight.w500,
          ),
        ),
        for (final s in sources)
          PListItem(
            key: ValueKey('assistant-source-${s.n}'),
            prefix: const Icon(LucideIcons.fileText),
            title: titleOf(s),
            detail: s.from.isEmpty ? null : s.from,
            gutter: 0,
            verticalPadding: PSpacing.x2_5,
          ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      key: const ValueKey('assistant-progress'),
      spacing: PSpacing.x2,
      children: [
        PProgressCircle(size: PProgressCircleSize.s24, semanticsLabel: text),
        Expanded(
          child: ExcludeSemantics(
            child: PText(
              text,
              style: PTypography.t3.copyWith(
                color: context.colors.fgNeutralMuted,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _FailureCallout extends StatelessWidget {
  const _FailureCallout({
    required this.code,
    required this.dailyLimit,
    required this.onRetry,
    required this.onReKey,
    required this.onSettings,
    required this.onNewChat,
  });

  final String code;
  final String dailyLimit;
  final VoidCallback onRetry;
  final VoidCallback onReKey;
  final VoidCallback onSettings;
  final VoidCallback onNewChat;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final v = assistantFailureView(
      l,
      code,
      dailyLimit: dailyLimit,
      resetTime: assistantResetTime(),
    );
    final (String? label, VoidCallback? onTap) = switch (v.action) {
      AssistantFailureAction.none => (null, null),
      AssistantFailureAction.retry => (l.assistantChatRetry, onRetry),
      AssistantFailureAction.reKey => (l.assistantChatReKey, onReKey),
      AssistantFailureAction.settings => (
        l.assistantChatGoSettings,
        onSettings,
      ),
      AssistantFailureAction.newChat => (l.assistantChatNewChat, onNewChat),
    };
    return PCallout(
      key: ValueKey('assistant-failure-$code'),
      tone: v.tone,
      description: v.text,
      alert: true,
      actions: [
        if (label != null)
          PButton(
            key: const ValueKey('assistant-failure-action'),
            label: label,
            variant: PButtonVariant.neutralOutline,
            size: PButtonSize.small,
            onPressed: onTap,
          ),
      ],
    );
  }
}

/// 시트 바닥에 고정하는 줄 — 입력 줄, 닫힌 대화면 그 자리에 안내 한 줄 + [이 주제로 새 대화].
///
/// 2026-12-01 사용자 결정(시뮬레이터 실제 화면): 채팅 앱처럼 입력 줄은 바닥에 둔다 — 디자인 판 3 의 "입력은 대화 끝에
/// 흐름대로" 를 뒤집었다. 시트의 바닥 줄(`PBottomSheetContent.footerRow`)에 놓여 안전 영역 · 키보드 위에 서고, 위의
/// 대화만 스크롤된다.
class AssistantChatFooter extends StatelessWidget {
  const AssistantChatFooter({
    super.key,
    required this.state,
    required this.input,
    required this.inputFocus,
    required this.onSend,
    required this.onContinueNew,
  });

  final AssistantChatState state;
  final TextEditingController input;
  final FocusNode inputFocus;
  final VoidCallback onSend;
  final VoidCallback onContinueNew;

  @override
  Widget build(BuildContext context) => state.closed
      ? _Closed(turnCount: state.turns.length, onContinueNew: onContinueNew)
      : _Composer(
          input: input,
          focus: inputFocus,
          busy: state.pending != null,
          onSend: onSend,
        );
}

/// 닫힌 대화 — 입력 줄 자리(시트 바닥)에 안내 한 줄 + [이 주제로 새 대화].
class _Closed extends StatelessWidget {
  const _Closed({required this.turnCount, required this.onContinueNew});
  final int turnCount;
  final VoidCallback onContinueNew;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      key: const ValueKey('assistant-closed'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: PSpacing.x3,
      children: [
        PText(
          turnCount >= kAssistantMaxTurns
              ? l.assistantChatClosedTurns
              : l.assistantChatClosedOther,
          style: PTypography.t4.copyWith(color: context.colors.fgNeutralMuted),
        ),
        PButton(
          key: const ValueKey('assistant-continue-new'),
          label: l.assistantChatContinueNew,
          variant: PButtonVariant.neutralWeak,
          onPressed: onContinueNew,
        ),
      ],
    );
  }
}

/// 입력 줄(시트 바닥 고정) — Field(이름 숨김 · 글자 수 500) + Textarea + 보내기(neutralSolid 아이콘). 답을 기다리는 동안
/// 보내기는 막힌다.
class _Composer extends StatelessWidget {
  const _Composer({
    required this.input,
    required this.focus,
    required this.busy,
    required this.onSend,
  });

  final TextEditingController input;
  final FocusNode focus;
  final bool busy;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: input,
      builder: (context, _) {
        final can = !busy && input.text.trim().isNotEmpty;
        return Row(
          key: const ValueKey('assistant-composer'),
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: PSpacing.x2,
          children: [
            Expanded(
              child: PField(
                maxGraphemeCount: kAssistantQuestionMax,
                child: PTextarea(
                  key: const ValueKey('assistant-input'),
                  controller: input,
                  focusNode: focus,
                  placeholder: l.assistantChatPlaceholder,
                  semanticLabel: l.assistantChatInputLabel,
                  // 높이가 정해진 시트의 바닥 줄 — 그 높이부터 칸 안에서 스크롤(textarea 스펙 "maxHeight 자리마다",
                  // 시트 안 Textarea 들과 같은 200). 여러 줄로 자라도 대화 영역만 줄고 시트 밖으로 나가지 않는다
                  maxHeight: 200,
                ),
              ),
            ),
            PButton.icon(
              key: const ValueKey('assistant-send'),
              icon: LucideIcons.arrowUp,
              semanticLabel: l.assistantChatSend,
              onPressed: can ? onSend : null,
            ),
          ],
        );
      },
    );
  }
}
