import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_providers.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_status.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_error_text.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text_button/p_text_button.dart';
import 'package:groo_damda_app/shared/ds/toggle/p_toggle.dart';

/// 키를 받는 곳 — Anthropic Console 의 API Keys. 바깥 브라우저로 연다(설정의 처리방침 · 설명서와 같은 길).
final Uri kAnthropicConsoleKeysUrl = Uri.parse(
  'https://console.anthropic.com/settings/keys',
);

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
}) async {
  final l = AppLocalizations.of(context);
  final probe = _DirtyProbe();
  final ok = await PBottomSheet.show<bool>(
    context,
    form: true,
    isDirty: () => probe.dirty(),
    leaveCopy: PLeaveConfirmCopy(
      title: l.sheetLeaveTitle,
      description: l.sheetLeaveDescription,
      stayLabel: l.sheetLeaveStay,
      leaveLabel: l.sheetLeaveLeave,
    ),
    builder: (_) => _KeySheet(probe: probe, replace: replace),
  );
  return ok ?? false;
}

class _DirtyProbe {
  bool Function() dirty = () => false;
}

class _KeySheet extends ConsumerStatefulWidget {
  const _KeySheet({required this.probe, required this.replace});

  final _DirtyProbe probe;
  final bool replace;

  @override
  ConsumerState<_KeySheet> createState() => _KeySheetState();
}

class _KeySheetState extends ConsumerState<_KeySheet> {
  final _keyCtrl = TextEditingController();
  bool _reveal = false;
  bool _submitting = false;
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
      sheet?.close(true);
    } catch (e) {
      // 응답을 못 받았으면 등록됐을 수 있다 — 상태를 다시 받는다
      if (e is ApiException && e.code == kApiNoResponseCode) {
        container.invalidate(assistantStatusProvider);
      }
      if (!mounted) return;
      setState(() {
        _error = assistantErrorText(l, e);
        _submitting = false;
      });
    } finally {
      if (busy) sheet?.setBusy(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.colors;
    final hasText = _keyCtrl.text.trim().isNotEmpty;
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
                if (hasText && !_submitting) _submit();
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
      footer: [
        PButton(
          label: l.assistantConsentCancel,
          variant: PButtonVariant.neutralWeak,
          size: PButtonSize.large,
          onPressed: _submitting
              ? null
              : () => PBottomSheet.of(context).requestClose(),
        ),
        PButton(
          key: const ValueKey('assistant-key-submit'),
          label: l.assistantKeySubmit,
          size: PButtonSize.large,
          loading: _submitting,
          onPressed: hasText && !_submitting ? _submit : null,
        ),
      ],
    );
  }
}
