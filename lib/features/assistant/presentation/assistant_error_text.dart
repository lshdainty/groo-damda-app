import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_status.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';
import 'package:groo_damda_app/shared/ui/confirm_fail_snackbar.dart';

/// "$0.30" — 금액 글자에 달러 기호를 붙인다(웹과 같은 꼴, 문구의 {amount} · {min} · {max} 자리).
String assistantDollars(String amount) => '\$$amount';

/// 설정에서 한 일 — 실패하면 무엇이 안 됐는지 말한다. 웹 `assistant:fail.*` 와 한 벌.
enum AssistantAction {
  turnOn,
  turnOff,
  consent,
  limit,
  keyAdd,
  keyReplace,
  keyDelete;

  /// "…하지 못했어요." 한 문장 — [다시 시도] 가 붙는 띠의 글(snackbar.md 글)
  String failed(AppLocalizations l) => switch (this) {
    turnOn => l.assistantFailTurnOn,
    turnOff => l.assistantFailTurnOff,
    consent => l.assistantFailConsent,
    limit => l.assistantFailLimit,
    keyAdd => l.assistantFailKeyAdd,
    keyReplace => l.assistantFailKeyReplace,
    keyDelete => l.assistantFailKeyDelete,
  };

  /// "…하지 못했어요. 잠시 뒤 다시 시도해주세요." — [다시 시도] 가 없는 자리
  String failedLater(AppLocalizations l) =>
      '${failed(l)} ${l.assistantFailLater}';
}

/// 화면이 아는 까닭 — 모르면 null. 서버 글은 쓰지 않는다(문서 §6). 웹 `assistant.error.*` 와 한 벌.
String? _reason(AppLocalizations l, Object error, String maxLimit) {
  if (error is! ApiException) return null;
  return switch (error.code) {
    'ASSIST_001' => l.assistantErrAssist001,
    'ASSIST_002' => l.assistantErrAssist002,
    'ASSIST_003' => l.assistantErrAssist003,
    'ASSIST_004' => l.assistantErrAssist004,
    'ASSIST_005' => l.assistantErrAssist005,
    'ASSIST_006' => l.assistantErrAssist006,
    'ASSIST_007' => l.assistantErrAssist007,
    'ASSIST_008' => l.assistantErrAssist008(
      assistantDollars(kAssistantMinLimit),
      assistantDollars(maxLimit),
    ),
    'ASSIST_012' => l.assistantErrAssist012,
    // 망 오류 두 갈래(오프라인 · 서버에 닿지 못함) — 웹 `assistant:error.offline` · `error.network` 와 같은 글
    'NETWORK' => networkErrorText(l),
    _ => null,
  };
}

/// 실패 글([다시 시도] 없는 자리). 까닭을 알면 까닭을, 모르면 무엇이 안 됐는지 말한다. 화면을 떠난 뒤([left])에는 까닭만으로
/// 무엇인지 알 수 없어 늘 무엇이 안 됐는지 말한다. 됐는지 모르면([isUnconfirmedSave]) 실패로 말하지 않는다.
String assistantErrorText(
  AppLocalizations l,
  Object error, {
  required AssistantAction action,
  bool left = false,
  String maxLimit = '1.00',
}) {
  if (isUnconfirmedSave(error)) return l.assistantErrUnconfirmed;
  return (left ? null : _reason(l, error, maxLimit)) ?? action.failedLater(l);
}

/// 설정 쓰기의 [다시 시도] — 띠가 떠 있는 사이 화면을 떠났고 또 실패하면, 같은 띠를 다시 띄우지 않고 [다시 시도] 없이
/// 무엇이 안 됐는지만 말한다.
class AssistantRetry {
  AssistantRetry({
    required this.onScreen,
    required this.snack,
    required this.l,
    required this.action,
    required this.request,
    required this.done,
  });

  /// 화면이 지금 보이는가([onScreenOf])
  final bool Function() onScreen;
  final PSnackbarApi? snack;
  final AppLocalizations l;
  final AssistantAction action;
  final Future<void> Function() request;

  /// 성공했을 때 할 일
  final VoidCallback done;
  var _told = false;

  Future<void> retry() async {
    _told = false;
    try {
      await request();
    } catch (e) {
      if (isUnconfirmedSave(e) || onScreen()) rethrow;
      _told = true;
      showAssistantLeft(snack, l, action);
    }
  }

  void onRetried() {
    if (!_told) done();
  }
}

/// 화면을 떠난 뒤의 실패 띠 — [다시 시도] 가 없다
void showAssistantLeft(
  PSnackbarApi? snack,
  AppLocalizations l,
  AssistantAction action,
) => snack?.show(message: action.failedLater(l), tone: PSnackbarTone.critical);

/// 설정 쓰기가 실패한 띠 — 화면에 있으면 [다시 시도] 와 함께, 떠났으면 [다시 시도] 없이.
void showAssistantFail(
  AssistantRetry again, {
  required Object error,
  required VoidCallback onUnconfirmed,
}) {
  final AssistantRetry(:snack, :l, :action) = again;
  if (!isUnconfirmedSave(error) && !again.onScreen()) {
    showAssistantLeft(snack, l, action);
    return;
  }
  showConfirmFailSnackbar(
    snack,
    error: error,
    // [다시 시도] 가 붙은 띠라 한 문장 — 망 오류는 앞 문장만(snackbar.md 글)
    message: error is ApiException && error.code == 'NETWORK'
        ? networkErrorShortText(l)
        : _reason(l, error, '1.00') ?? action.failed(l),
    retryLabel: l.actionRetry,
    retry: again.retry,
    onRetried: again.onRetried,
    unconfirmedMessage: l.assistantErrUnconfirmed,
    onUnconfirmed: onUnconfirmed,
  );
}
