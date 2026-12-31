import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_providers.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_status.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_consent_sheet.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_error_text.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_key_sheet.dart';
import 'package:groo_damda_app/features/expense/presentation/tx_form_parts.dart'
    show DecimalFormatter;
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/callout/p_callout.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';
import 'package:groo_damda_app/shared/ui/confirm_fail_snackbar.dart';

/// 설정 > 담다 챗봇 구획(13-④-a, 디자인 "설정 구획" 폰). 목록 제목 + 스위치 줄 + 키 줄 + 하루 요금 상한 칸.
///
/// - 쓸 수 없는 사람(`available=false`)에게는 구획째 그리지 않는다. 받는 동안도 그리지 않는다.
/// - 스위치를 켤 때 동의가 없거나 낮은 판이면(`consentRequired`) 알림 한 장 → 동의해야 `{enabled, consent}` 로 켠다.
///   켜 둔 채 판이 바뀌었으면 구획 안 Callout 이 다시 동의를 받는다. 끄면 바로 꺼진다(이력 · 키는 남는다).
/// - 키 줄은 등록 여부와 시각만 — 키의 어떤 부분도 보이지 않는다.
/// - 상한은 글자로 다룬다("0.30") — 범위 검사는 정수 센트([AssistantCents]).
class AssistantSettingsSection extends ConsumerStatefulWidget {
  const AssistantSettingsSection({super.key});

  @override
  ConsumerState<AssistantSettingsSection> createState() =>
      _AssistantSettingsSectionState();
}

enum _Busy { toggle, consent, saveLimit, resetLimit }

class _AssistantSettingsSectionState
    extends ConsumerState<AssistantSettingsSection> {
  final _limitCtrl = TextEditingController();

  /// 칸에 마지막으로 넣은 서버 값 — 칸이 이 값과 같으면(고치지 않았으면) 서버 값이 바뀔 때 따라간다.
  String? _syncedLimit;
  String? _limitServerError;
  _Busy? _busy;

  static const _gutter = EdgeInsets.symmetric(
    horizontal: PSpacing.globalGutter,
  );

  @override
  void initState() {
    super.initState();
    _limitCtrl.addListener(_onLimitText);
  }

  void _onLimitText() {
    if (!mounted) return;
    setState(() => _limitServerError = null);
  }

  @override
  void dispose() {
    _limitCtrl.dispose();
    super.dispose();
  }

  void _syncLimit(AssistantStatus s) {
    if (_syncedLimit == s.dailyCostLimit) return;
    final untouched = _syncedLimit == null || _limitCtrl.text == _syncedLimit;
    _syncedLimit = s.dailyCostLimit;
    if (untouched) {
      _limitCtrl.removeListener(_onLimitText);
      _limitCtrl.text = s.dailyCostLimit;
      _limitCtrl.addListener(_onLimitText);
    }
  }

  void _setBusy(_Busy? b) {
    if (mounted) setState(() => _busy = b);
  }

  void _refresh(ProviderContainer c) => c.invalidate(assistantStatusProvider);

  /// 설정 쓰기 하나 — 실패는 스낵바(+ 다시 시도), 화면을 떠났으면 [다시 시도] 없이. 응답을 못 받았으면 "바뀌었는지
  /// 확인하지 못했어요" + 다시 받기.
  Future<bool> _write(
    _Busy kind,
    AssistantAction action,
    Future<void> Function() request, {
    required String okMessage,
  }) async {
    final onScreen = onScreenOf(context);
    final l = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final snack = PSnackbar.maybeOf(context);
    Future<void> run() async {
      _setBusy(kind);
      try {
        await request();
      } finally {
        _setBusy(null);
      }
    }

    void done() {
      _refresh(container);
      snack?.show(message: okMessage);
    }

    try {
      await run();
    } catch (e) {
      // 켜려는데 동의가 같이 와야 한다 — 알림 한 장(문서 §6 ASSIST_004)
      if (e is ApiException && e.code == 'ASSIST_004' && onScreen()) {
        _refresh(container);
        return false;
      }
      showAssistantFail(
        AssistantRetry(
          onScreen: onScreen,
          snack: snack,
          l: l,
          action: action,
          request: run,
          done: done,
        ),
        error: e,
        onUnconfirmed: () => _refresh(container),
      );
      return false;
    }
    done();
    return true;
  }

  Future<void> _turnOn(AssistantStatus s) async {
    final onScreen = onScreenOf(context);
    final l = AppLocalizations.of(context);
    final repoFuture = ref.read(assistantSettingsRepositoryProvider.future);
    if (!(s.consentRequired || s.consentAt == null)) {
      var askConsent = false;
      await _write(_Busy.toggle, AssistantAction.turnOn, () async {
        try {
          await (await repoFuture).updateSettings(enabled: true);
        } on ApiException catch (e) {
          if (e.code == 'ASSIST_004') askConsent = true;
          rethrow;
        }
      }, okMessage: l.assistantSettingsTurnedOn);
      if (!askConsent || !onScreen()) return;
    }
    if (!mounted) return;
    final agreed = await showAssistantConsentSheet(
      context,
      dailyLimit: s.dailyCostLimit,
    );
    if (!agreed || !mounted) return;
    await _write(
      _Busy.toggle,
      AssistantAction.turnOn,
      () async =>
          (await repoFuture).updateSettings(enabled: true, consent: true),
      okMessage: l.assistantSettingsTurnedOn,
    );
  }

  Future<void> _turnOff() async {
    final l = AppLocalizations.of(context);
    final repoFuture = ref.read(assistantSettingsRepositoryProvider.future);
    await _write(
      _Busy.toggle,
      AssistantAction.turnOff,
      () async => (await repoFuture).updateSettings(enabled: false),
      okMessage: l.assistantSettingsTurnedOff,
    );
  }

  Future<void> _agreeAgain(AssistantStatus s) async {
    final l = AppLocalizations.of(context);
    final repoFuture = ref.read(assistantSettingsRepositoryProvider.future);
    final agreed = await showAssistantConsentSheet(
      context,
      dailyLimit: s.dailyCostLimit,
      again: true,
    );
    if (!agreed || !mounted) return;
    await _write(
      _Busy.consent,
      AssistantAction.consent,
      () async => (await repoFuture).updateSettings(consent: true),
      okMessage: l.assistantSettingsTurnedOn,
    );
  }

  Future<void> _openKeySheet() async {
    final l = AppLocalizations.of(context);
    final snack = PSnackbar.maybeOf(context);
    final ok = await showAssistantKeySheet(context, replace: false);
    if (ok) snack?.show(message: l.assistantKeyAdded);
  }

  /// 키 줄을 누르면 — 수정 시트(바꾸기 + 바닥 왼쪽 [지우기]). 줄 끝에 동작 둘을 두지 않는다(list.md "줄의 동작은 들어간 화면에").
  Future<void> _openKeyEdit() async {
    final l = AppLocalizations.of(context);
    final snack = PSnackbar.maybeOf(context);
    final result = await showAssistantKeyEditSheet(context);
    switch (result) {
      case AssistantKeySheetResult.saved:
        snack?.show(message: l.assistantKeyReplaced);
      case AssistantKeySheetResult.deleted:
        snack?.show(message: l.assistantKeyDeleted);
      case null:
        break;
    }
  }

  /// 칸의 글이 틀렸으면 그 문장, 맞으면 null. 빈 칸은 오류로 보이지 않는다([저장] 이 꺼진다).
  String? _limitLocalError(AppLocalizations l, AssistantStatus s) {
    final text = _limitCtrl.text.trim();
    if (text.isEmpty) return null;
    final cents = AssistantCents.parse(text);
    if (cents == null) return l.assistantLimitBadFormat;
    final max = AssistantCents.parse(s.dailyCostMax) ?? 100;
    if (cents < 1 || cents > max) {
      return l.assistantLimitOutOfRange(
        assistantDollars(kAssistantMinLimit),
        assistantDollars(s.dailyCostMax),
      );
    }
    return null;
  }

  Future<void> _saveLimit(AssistantStatus s) async {
    final onScreen = onScreenOf(context);
    final snack = PSnackbar.maybeOf(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final l = AppLocalizations.of(context);
    final cents = AssistantCents.parse(_limitCtrl.text);
    if (cents == null) return;
    final value = AssistantCents.format(cents);
    final repoFuture = ref.read(assistantSettingsRepositoryProvider.future);
    FocusScope.of(context).unfocus();
    try {
      _setBusy(_Busy.saveLimit);
      await (await repoFuture).updateSettings(dailyCostLimit: value);
    } on ApiException catch (e) {
      final left = !onScreen();
      if (e.code == 'ASSIST_008' && !left) {
        setState(
          () => _limitServerError = assistantErrorText(
            l,
            e,
            action: AssistantAction.limit,
            maxLimit: s.dailyCostMax,
          ),
        );
        return;
      }
      if (isUnconfirmedSave(e)) _refresh(container);
      snack?.show(
        message: assistantErrorText(
          l,
          e,
          action: AssistantAction.limit,
          left: left,
        ),
        tone: PSnackbarTone.critical,
      );
      return;
    } finally {
      _setBusy(null);
    }
    _refresh(container);
    // 칸은 보낸 값 그대로 — 받은 서버 값이 같으면 그대로 맞는다
    if (mounted) _limitCtrl.text = value;
    snack?.show(message: l.assistantLimitSaved);
  }

  Future<void> _resetLimit() async {
    final l = AppLocalizations.of(context);
    final repoFuture = ref.read(assistantSettingsRepositoryProvider.future);
    // 칸을 서버 값에 다시 맞춘다 — 받은 뒤 따라가게
    _limitCtrl.text = _syncedLimit ?? '';
    await _write(
      _Busy.resetLimit,
      AssistantAction.limit,
      () async => (await repoFuture).updateSettings(resetDailyCostLimit: true),
      okMessage: l.assistantLimitSaved,
    );
  }

  // 실패하면 제목까지 새로 서는 구역 — [다시 시도] 가 성공하면 초점이 새 제목으로 간다
  @override
  Widget build(BuildContext context) => PFocusRegion(child: _section(context));

  Widget _section(BuildContext context) {
    final l = AppLocalizations.of(context);
    final async = ref.watch(assistantStatusProvider);
    final s = async.value;
    if (s == null) {
      // 다시 받는 동안에도 자리를 남긴다 — 구역이 통째로 비었다 다시 서지 않고, 단추에 진행 원을 건다
      if (async.hasError) return _failed(l, retrying: async.isLoading);
      return const SizedBox.shrink();
    }
    if (!s.available) return const SizedBox.shrink();
    _syncLimit(s);
    // 목록 제목 위 16 — 설정 메뉴의 다른 묶음과 같다(구획을 숨기면 여백도 없다)
    return Padding(
      padding: const EdgeInsets.only(top: PSpacing.x4),
      child: Column(
        key: const ValueKey('assistant-settings'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PListHeader(
            title: l.assistantSettingsSection,
            variant: PListHeaderVariant.boldSolid,
          ),
          PList(children: [_switchRow(l, s), _keyRow(l, s)]),
          if (s.enabled && s.consentRequired)
            Padding(
              padding: _gutter.copyWith(top: PSpacing.x2),
              child: PCallout(
                key: const ValueKey('assistant-consent-again'),
                tone: PCalloutTone.warning,
                description: l.assistantConsentAgain,
                // 웹과 같은 Callout 링크 "안내 보기" → 알림 한 장([동의하기])
                link: PCalloutLink(
                  label: l.assistantConsentReview,
                  onPressed: () {
                    if (_busy == null) _agreeAgain(s);
                  },
                ),
              ),
            ),
          if (s.enabled)
            Padding(
              padding: _gutter.copyWith(top: PSpacing.x2),
              child: PCallout(
                key: const ValueKey('assistant-mask-note'),
                tone: PCalloutTone.informative,
                description: l.assistantSettingsMaskNote,
              ),
            ),
          Padding(
            padding: _gutter.copyWith(top: PSpacing.x3),
            child: _limitField(l, s),
          ),
        ],
      ),
    );
  }

  Widget _failed(AppLocalizations l, {required bool retrying}) => Padding(
    padding: const EdgeInsets.only(top: PSpacing.x4),
    child: Column(
      key: const ValueKey('assistant-settings-failed'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PListHeader(
          title: l.assistantSettingsSection,
          variant: PListHeaderVariant.boldSolid,
        ),
        Padding(
          padding: _gutter,
          child: PKeepFocusWhenGone(
            child: PCallout(
              tone: PCalloutTone.critical,
              description: l.assistantSettingsLoadError,
              actions: [
                PButton(
                  label: l.actionRetry,
                  variant: PButtonVariant.neutralOutline,
                  size: PButtonSize.small,
                  loading: retrying,
                  onPressed: () => ref.invalidate(assistantStatusProvider),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _switchRow(AppLocalizations l, AssistantStatus s) {
    final at = s.enabled ? formatMemoStamp(s.consentAt) : '';
    return PListSwitchItem(
      key: const ValueKey('assistant-switch'),
      title: l.assistantSettingsSwitch,
      detail: s.enabled
          ? (at.isEmpty
                ? l.assistantSettingsOffNote
                : '${l.assistantSettingsConsentAt(at)}\n'
                      '${l.assistantSettingsOffNote}')
          : l.assistantSettingsSwitchOff,
      checked: s.enabled,
      onChanged: _busy != null ? null : (on) => on ? _turnOn(s) : _turnOff(),
    );
  }

  Widget _keyRow(AppLocalizations l, AssistantStatus s) {
    final at = formatMemoStamp(s.keyRegisteredAt);
    final detail = !s.keyRegistered
        ? l.assistantKeyNone
        : at.isEmpty
        ? l.assistantKeyRegisteredNoTime
        : l.assistantKeyRegistered(at);
    final idle = _busy == null;
    // 키가 있으면 줄 전체가 수정 시트를 연다(바꾸기 · 지우기는 들어간 시트에 — list.md "줄의 동작은 들어간 화면에").
    // 없으면 동작이 [키 넣기] 하나라 줄 끝 글 단추 그대로다
    if (s.keyRegistered) {
      return PListButtonItem(
        key: const ValueKey('assistant-key-row'),
        title: l.assistantKeyLabel,
        detail: detail,
        suffix: const ExcludeSemantics(child: Icon(LucideIcons.chevronRight)),
        onTap: idle ? _openKeyEdit : null,
      );
    }
    return PListItem(
      key: const ValueKey('assistant-key-row'),
      title: l.assistantKeyLabel,
      detail: detail,
      suffix: PListAction(
        child: PButton(
          key: const ValueKey('assistant-key-add'),
          label: l.assistantKeyAdd,
          variant: PButtonVariant.neutralWeak,
          size: PButtonSize.small,
          onPressed: idle ? _openKeySheet : null,
        ),
      ),
    );
  }

  Widget _limitField(AppLocalizations l, AssistantStatus s) {
    final local = _limitLocalError(l, s);
    final error = local ?? _limitServerError;
    final cents = AssistantCents.parse(_limitCtrl.text);
    final current = AssistantCents.parse(s.dailyCostLimit);
    final canSave =
        _busy == null && local == null && cents != null && cents != current;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PSpacing.x2,
      children: [
        PField(
          key: const ValueKey('assistant-limit-field'),
          label: l.assistantLimitLabel,
          description: l.assistantLimitHelp(
            assistantDollars(kAssistantMinLimit),
            assistantDollars(s.dailyCostMax),
            assistantDollars(kAssistantDefaultLimit),
          ),
          errorMessage: error,
          invalid: error != null,
          child: PInput(
            controller: _limitCtrl,
            prefixText: r'$',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [DecimalFormatter(maxFrac: 2)],
            tabularFigures: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) {
              if (canSave) _saveLimit(s);
            },
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: PSpacing.x2,
          children: [
            if (s.dailyCostCustom)
              PButton(
                key: const ValueKey('assistant-limit-reset'),
                label: l.assistantLimitReset,
                variant: PButtonVariant.ghost,
                size: PButtonSize.small,
                loading: _busy == _Busy.resetLimit,
                onPressed: _busy == null ? _resetLimit : null,
              ),
            PButton(
              key: const ValueKey('assistant-limit-save'),
              label: l.assistantLimitSave,
              variant: PButtonVariant.neutralWeak,
              size: PButtonSize.small,
              loading: _busy == _Busy.saveLimit,
              onPressed: canSave ? () => _saveLimit(s) : null,
            ),
          ],
        ),
      ],
    );
  }
}
