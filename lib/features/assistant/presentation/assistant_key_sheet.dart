import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_providers.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_status.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_error_text.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text_button/p_text_button.dart';
import 'package:groo_damda_app/shared/ds/toggle/p_toggle.dart';
import 'package:groo_damda_app/shared/forms/form_delete_footer.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';
import 'package:groo_damda_app/shared/ui/confirm_fail_snackbar.dart';

/// 키를 받는 곳 — Anthropic Console 의 API Keys. 바깥 브라우저로 연다(설정의 처리방침 · 설명서와 같은 길).
final Uri kAnthropicConsoleKeysUrl = Uri.parse(
  'https://console.anthropic.com/settings/keys',
);

/// 키 시트가 닫힌 까닭 — 등록했다 · 지웠다. 그냥 닫으면 null.
enum AssistantKeySheetResult { saved, deleted }

/// 키 넣기 · 바꾸기 시트(디자인 "키 넣기" 1280 미만). 등록되면 true.
///
/// **키를 남기지 않는다.**
/// - 칸은 가린 입력(눈 Toggle 로 잠깐 벗겨 볼 수 있다) · `secret`(키보드 사전 · 추천 · 학습 끔) · 자동 완성 없음.
/// - 친 값은 이 시트 State 의 컨트롤러에만 있다 — provider · prefs · 보안 저장소 · 로그에 쓰지 않는다.
/// - 보내면 결과와 상관없이 컨트롤러를 바로 비운다(거절되면 다시 붙여 넣는다). 시트가 닫히면 컨트롤러를 버린다.
/// - 저장소가 올리는 오류는 원인(요청)을 뗀 코드뿐이다.
Future<bool> showAssistantKeySheet(
  BuildContext context, {
  required bool replace,
}) async =>
    await _showKeySheet(context, replace: replace, edit: false) ==
    AssistantKeySheetResult.saved;

/// 등록된 키의 수정 시트 — 설정의 키 줄을 누르면 연다(list.md "줄의 동작은 들어간 화면에", QA 5차 8 판정 B).
/// 본 일은 바꾸기(새 키 입력 — [showAssistantKeySheet] 의 바꾸기와 같은 입력 · 검증 · 저장)이고, 바닥 왼쪽 [지우기]
/// (ghost + critical)가 확인창을 거쳐 키를 지운다(bottom-sheet.md "바닥 왼쪽 [삭제]"). 바닥에 [취소] 는 두지 않는다 — 위 닫기 버튼이 있다.
Future<AssistantKeySheetResult?> showAssistantKeyEditSheet(
  BuildContext context,
) => _showKeySheet(context, replace: true, edit: true);

Future<AssistantKeySheetResult?> _showKeySheet(
  BuildContext context, {
  required bool replace,
  required bool edit,
}) {
  final l = AppLocalizations.of(context);
  final probe = _DirtyProbe();
  return PBottomSheet.show<AssistantKeySheetResult>(
    context,
    form: true,
    isDirty: () => probe.dirty(),
    leaveCopy: PLeaveConfirmCopy(
      title: l.sheetLeaveTitle,
      description: l.sheetLeaveDescription,
      stayLabel: l.sheetLeaveStay,
      leaveLabel: l.sheetLeaveLeave,
    ),
    builder: (_) => _KeySheet(probe: probe, replace: replace, edit: edit),
  );
}

class _DirtyProbe {
  bool Function() dirty = () => false;
}

class _KeySheet extends ConsumerStatefulWidget {
  const _KeySheet({
    required this.probe,
    required this.replace,
    required this.edit,
  });

  final _DirtyProbe probe;
  final bool replace;

  /// 등록된 키의 수정 시트 — 바닥 왼쪽 [지우기] + 오른쪽 [등록].
  final bool edit;

  @override
  ConsumerState<_KeySheet> createState() => _KeySheetState();
}

class _KeySheetState extends ConsumerState<_KeySheet> {
  final _keyCtrl = TextEditingController();
  bool _reveal = false;
  bool _submitting = false;
  bool _deleting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.probe.dirty = () => _keyCtrl.text.isNotEmpty;
    _keyCtrl.addListener(_onText);
  }

  void _onText() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.probe.dirty = () => false;
    // 닫히면 친 값을 비우고 버린다(듣는 쪽을 먼저 뗀다 — 사라진 State 에 setState 하지 않게)
    _keyCtrl
      ..removeListener(_onText)
      ..clear()
      ..dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final l = AppLocalizations.of(context);
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      if (!mounted) return;
      if (text.isEmpty) {
        setState(() => _error = l.assistantKeyPasteFailed);
        return;
      }
      _keyCtrl.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      setState(() => _error = null);
    } catch (_) {
      if (mounted) setState(() => _error = l.assistantKeyPasteFailed);
    }
  }

  Future<void> _openConsole() async {
    try {
      await launchUrl(
        kAnthropicConsoleKeysUrl,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // 열 앱이 없다 — 안내 글에 곳이 적혀 있다
    }
  }

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);
    final key = _keyCtrl.text.trim();
    // 보내기 전에 화면이 먼저 본다 — 백엔드 규칙과 같다. 걸리면 보내지 않고 값을 남긴다
    switch (checkAssistantKey(key)) {
      case AssistantKeyShape.badFormat:
        setState(() => _error = l.assistantKeyInvalidFormat);
        return;
      case AssistantKeyShape.badLength:
        setState(() => _error = l.assistantKeyInvalidLength);
        return;
      case AssistantKeyShape.ok:
        break;
    }
    final onScreen = onScreenOf(context);
    final snack = PSnackbar.maybeOf(context);
    final sheet = PBottomSheet.maybeOf(context);
    final container = ProviderScope.containerOf(context, listen: false);
    // 보낸다 — 이제 칸에 남기지 않는다(거절되면 다시 붙여 넣는다)
    _keyCtrl.clear();
    setState(() {
      _submitting = true;
      _error = null;
    });
    sheet?.setBusy(true);
    var busy = true;
    try {
      final repo = await container.read(
        assistantSettingsRepositoryProvider.future,
      );
      await repo.registerKey(key);
      container.invalidate(assistantStatusProvider);
      sheet?.setBusy(false);
      busy = false;
      sheet?.close(AssistantKeySheetResult.saved);
    } catch (e) {
      // 응답을 못 받았으면 등록됐을 수 있다 — 상태를 다시 받는다
      if (isUnconfirmedSave(e)) container.invalidate(assistantStatusProvider);
      final left = !onScreen();
      final message = assistantErrorText(
        l,
        e,
        action: widget.replace
            ? AssistantAction.keyReplace
            : AssistantAction.keyAdd,
        left: left,
      );
      if (left) snack?.show(message: message, tone: PSnackbarTone.critical);
      if (!mounted) return;
      setState(() {
        _error = message;
        _submitting = false;
      });
    } finally {
      if (busy) sheet?.setBusy(false);
    }
  }

  /// [지우기] → 확인창 → 지움. 확인창 뒤 실패는 확인창을 닫고 critical 스낵바 + [다시 시도](묻지 않고 바로 지움) — 시트는 열린 채다.
  /// 지우는 동안과 지운 뒤 닫히기 전에는 두 버튼을 막는다.
  Future<void> _delete() async {
    if (_submitting || _deleting) return;
    final l = AppLocalizations.of(context);
    final sheet = PBottomSheet.of(context);
    final snack = PSnackbar.maybeOf(context);
    final container = ProviderScope.containerOf(context, listen: false);
    void refresh() => container.invalidate(assistantStatusProvider);
    Future<void> request() async {
      final repo = await container.read(
        assistantSettingsRepositoryProvider.future,
      );
      await repo.deleteKey();
    }

    // [다시 시도] 로 지웠다 — 시트가 열려 있으면 닫고(부른 쪽이 알린다), 이미 닫혔으면 여기서 알린다
    final again = AssistantRetry(
      onScreen: onScreenOf(context),
      snack: snack,
      l: l,
      action: AssistantAction.keyDelete,
      request: request,
      done: () {
        refresh();
        if (mounted) {
          sheet.close(AssistantKeySheetResult.deleted);
        } else {
          snack?.show(message: l.assistantKeyDeleted);
        }
      },
    );
    setState(() => _deleting = true);
    final ok = await askConfirmThenRequest(
      context,
      title: l.assistantKeyDeleteTitle,
      description: l.assistantKeyDeleteDesc,
      actionLabel: l.assistantKeyDelete,
      cancelLabel: l.actionCancel,
      request: request,
      failedMessage: AssistantAction.keyDelete.failed(l),
      retryLabel: l.actionRetry,
      retry: again.retry,
      onRetried: again.onRetried,
      kind: WriteKind.delete,
      unconfirmedMessage: l.assistantErrUnconfirmed,
      onUnconfirmed: refresh,
    );
    if (ok) {
      refresh();
      sheet.close(AssistantKeySheetResult.deleted);
      return;
    }
    if (mounted) setState(() => _deleting = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.colors;
    final hasText = _keyCtrl.text.trim().isNotEmpty;
    final cancel = PButton(
      label: l.assistantConsentCancel,
      variant: PButtonVariant.neutralWeak,
      size: PButtonSize.large,
      onPressed: _submitting
          ? null
          : () => PBottomSheet.of(context).requestClose(),
    );
    final submit = PButton(
      key: const ValueKey('assistant-key-submit'),
      // 제목과 같은 동사 — 넣기 / 바꾸기(button.md 206 "라벨은 사용자가 할 행동")
      label: widget.replace
          ? l.assistantKeySubmitReplace
          : l.assistantKeySubmitAdd,
      size: PButtonSize.large,
      loading: _submitting,
      onPressed: hasText && !_submitting && !_deleting ? _submit : null,
    );
    return PBottomSheetContent(
      title: widget.replace
          ? l.assistantKeyReplaceTitle
          : l.assistantKeyDialogTitle,
      closeLabel: l.actionClose,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: PSpacing.x4,
        children: [
          PField(
            key: const ValueKey('assistant-key-field'),
            label: l.assistantKeyFieldLabel,
            // 머리 오른쪽 보조 액션 — 붙여넣기
            headerAction: PFieldAction(
              label: l.assistantKeyPaste,
              onPressed: _submitting ? null : _paste,
            ),
            description: _submitting
                ? l.assistantKeyChecking
                : l.assistantKeyHelp,
            errorMessage: _error,
            invalid: _error != null,
            disabled: _submitting,
            child: PInput(
              controller: _keyCtrl,
              placeholder: l.assistantKeyPlaceholder,
              obscureText: !_reveal,
              secret: true,
              autofillHints: const [],
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.done,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) {
                if (hasText && !_submitting && !_deleting) _submit();
              },
              trailing: PToggle(
                semanticLabel: _reveal
                    ? l.assistantKeyHide
                    : l.assistantKeyShow,
                pressed: _reveal,
                pressFill: false,
                onChanged: (v) => setState(() => _reveal = v),
                icon: LucideIcons.eyeOff,
                pressedIcon: LucideIcons.eye500,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                keepAll(l.assistantKeyWhere),
                semanticsLabel: l.assistantKeyWhere,
                style: PTypography.t4.copyWith(color: colors.fgNeutralSubtle),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: PTextButton(
                  key: const ValueKey('assistant-key-console'),
                  label: l.assistantKeyConsoleLink,
                  onPressed: _openConsole,
                ),
              ),
            ],
          ),
        ],
      ),
      footer: widget.edit ? const [] : [cancel, submit],
      // 수정 시트 — 바닥 왼쪽 [지우기](ghost + critical, 글자만큼) + 오른쪽 [등록](남은 폭)
      footerRow: widget.edit
          ? PFormDeleteFooter(
              deleteLabel: l.assistantKeyDelete,
              onDelete: _submitting || _deleting ? null : _delete,
              save: submit,
            )
          : null,
    );
  }
}
