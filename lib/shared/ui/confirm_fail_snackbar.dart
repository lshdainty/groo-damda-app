import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/core/async/deleted_rows.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';

/// [다시 시도] 를 누른 때 함께 지워지거나 멈추는 것이 확인창이 보인 것보다 늘었으면 바로 하지 않는다 — 확인창을 새 내용으로 다시
/// 연다. 그대로거나 줄었으면 묻지 않고 한다(사용자가 이미 더 많이 잃는 것을 확인했다).
///
/// 늘 같은 글인 확인창에는 쓰지 않는다 — 똑같은 창이 다시 뜨면 왜 또 묻는지 알 수 없다(디자인시스템 판정).
class RetryRecheck {
  const RetryRecheck({
    required this.context,
    required this.grew,
    required this.askAgain,
    required this.leftMessage,
  });

  /// 확인창을 띄운 화면 — 떠났으면 다시 열지 않는다
  final BuildContext context;

  /// 지금 값을 읽어 확인창이 보인 것보다 늘었는가. 읽지 못하면 던진다 — 요청하지 않고 실패 띠가 다시 뜬다
  final Future<bool> Function() grew;

  /// 확인창을 새 내용으로 다시 연다 — 거기서 바로 성공했으면 true(그때 `onRetried` 를 한다)
  final Future<bool> Function() askAgain;

  /// 화면을 떠났을 때의 글 — [다시 시도] 가 없는 두 문장("…하지 못했어요. 잠시 뒤 다시 시도해주세요.")
  final String leftMessage;

  bool get _onScreen => onScreenOf(context)();
}

/// 화면이 지금 맨 위에 보이는가를 묻는 함수 — 닫혔거나 다른 화면 · 탭이 덮었으면 거짓. 요청 **전에** 받아 두고 끝난 뒤에 부른다
bool Function() onScreenOf(BuildContext context) => () {
  if (!context.mounted || !TickerMode.valuesOf(context).enabled) return false;
  BuildContext? at = context;
  while (at != null) {
    final route = ModalRoute.of(at);
    if (route == null) return true;
    if (!route.isCurrent) return false;
    at = route.navigator?.context;
  }
  return true;
};

/// 확인창 뒤 요청이 실패했을 때의 표시 — 디자인 확정(alert-dialog.md): **확인창 닫기 + critical 스낵바(6초) +
/// [다시 시도](묻지 않고 바로 요청)**. 스낵바 호스트는 길잡이 바깥이라 시트 · 확인창 **위**에 뜬다(snackbar.md).
///
/// 쓰는 자리는 "삭제 · 취소 · 해제 · 환불 취소" 같은 확인창 뒤 요청이다. 폼 저장 실패는 이게 아니다 — 창을 연 채 고쳐야 하니
/// 폼 맨 위 Callout 이 맞다.
///
/// - 요청(`request`)은 **silent** 로 보낸다(저장소 메서드의 `silent: true`) — 실패는 이 함수의 스낵바가 말한다.
/// - 실패 글(`failedMessage`)은 호출처가 준다(해요체 + 마침표, 서버 글 아님). [다시 시도] 글자(`retryLabel`)는 보통 `l.actionRetry`.
/// - 요청은 실패하면 **던진다**.
/// - 성공 뒷정리(무효화 · 시트 닫기)는 **두 길**이다. 확인창에서 바로 성공하면 돌려받은 `true`(ok)로, 실패한 뒤 [다시 시도] 로
///   성공하면 [onRetried] 로 한다. 둘 다 같은 일을 해야 지운 항목을 그린 시트가 남지 않는다.
///   [onRetried] 는 시트가 이미 닫힌 뒤에 불릴 수 있다 — 그 안에서 `context` 에 기대지 말고 `ProviderContainer` ·
///   미리 쥔 값을 쓴다(`mounted` 확인).
/// - [retry] 는 [다시 시도] 가 [request] 와 다른 일을 해야 할 때만 준다 — "지금 있는 전부" 를 지우는 요청처럼 나중에 다시 보내면
///   대상이 달라지는 것. 없으면 [request] 를 그대로 다시 한다.
/// - [recheck] 는 확인창이 함께 지워지는 것의 수 · 이름을 말했을 때 준다([RetryRecheck]).
/// - [rows] 는 요청이 향하는 줄이다. 줄을 지우거나 고치는 요청이면 꼭 넘긴다([showConfirmFailSnackbar]).
///
/// 응답을 읽지 못했거나 받지 못한 실패([isUnconfirmedSave])는 실패가 아니다 — 서버가 처리했을 수 있어 [다시 시도] 없이
/// [kind] 에 맞는 한 문장([unconfirmedWriteText] — "저장됐는지 · 삭제됐는지 · 처리됐는지 확인하지 못했어요.")을 띄우고
/// [onUnconfirmed](서버 상태를 다시 받게 하는 무효화 — 성공 알림은 넣지 않는다)를 부른다(검수 M3 — 다시 누르면 두 번 처리된다).
/// 돌려주는 값은 false 다(성공 알림을 띄우지 않게).
///
/// [kind] · [onUnconfirmed] 는 **필수**다 — 기본 글("저장됐는지")이 삭제 · 로그아웃에도 나가고, 다시 받기를 빠뜨린 자리가
/// 열 곳이었다(디자인시스템 판단 ①). 빠지면 컴파일이 잡는다. [unconfirmedMessage] 는 자기 글이 따로 있는 결제 · 해지만 준다.
///
/// 확인창을 띄우고 확정하면 [request] 를 한다. 돌려주는 값 — 요청까지 성공했으면 true. 취소했거나 실패했으면 false
/// (실패면 확인창이 닫힌 뒤 스낵바가 떠 있다).
///
/// ```dart
/// final ok = await askConfirmThenRequest(
///   context,
///   title: l.xxxDeleteTitle(name),
///   description: l.xxxDeleteConfirm,
///   actionLabel: l.actionDelete,
///   request: () => deleteXxx(container, id),
///   failedMessage: l.xxxDeleteFailed,
///   retryLabel: l.actionRetry,
///   onRetried: () => container.invalidate(xxxListProvider),
/// );
/// if (ok) container.invalidate(xxxListProvider);
/// ```
Future<bool> askConfirmThenRequest(
  BuildContext context, {
  String? title,
  required String description,
  String? cancelLabel,
  required String actionLabel,
  bool destructive = true,
  required Future<void> Function() request,
  Future<void> Function()? retry,
  RetryRecheck? recheck,
  required String failedMessage,
  required String retryLabel,
  List<RowRef> rows = const [],
  VoidCallback? onRetried,
  bool useRootNavigator = true,
  required WriteKind kind,
  required VoidCallback onUnconfirmed,
  String? unconfirmedMessage,
}) async {
  // 확인창이 닫히면 이 context 가 없을 수 있다(시트가 함께 닫힘) — 스낵바 길 · 글은 미리 쥔다.
  final snack = PSnackbar.maybeOf(context);
  final l = AppLocalizations.of(context);
  Object? failure;
  var succeeded = false;
  final confirmed = await PAlertDialog.show(
    context,
    title: title,
    description: description,
    cancelLabel: cancelLabel,
    actionLabel: actionLabel,
    destructive: destructive,
    useRootNavigator: useRootNavigator,
    // 확정이 끝날 때까지 버튼이 로딩이고 다음 누름을 버린다. 던지면 확인창이 열린 채 남으므로 여기서 삼킨다.
    onAction: () async {
      try {
        await request();
        succeeded = true;
      } catch (e) {
        failure = e;
      }
    },
  );
  if (confirmed && failure != null) {
    showConfirmFailSnackbar(
      snack,
      error: failure,
      message: failedMessage,
      retryLabel: retryLabel,
      rows: rows,
      retry: retry ?? request,
      recheck: recheck,
      onRetried: onRetried,
      unconfirmedMessage: unconfirmedMessage ?? unconfirmedWriteText(l, kind),
      onUnconfirmed: onUnconfirmed,
    );
  }
  return confirmed && succeeded;
}

/// critical 스낵바 + [다시 시도]. 다시 시도는 **묻지 않고** [retry] 를 바로 하고, 또 실패하면 같은 띠를 다시 띄운다.
/// [snack] 이 없으면(호스트 밖) 아무것도 하지 않는다 — 시험 · 호스트 없는 화면.
///
/// [rows] 가운데 하나라도 띠가 떠 있는 사이 이 앱에서 지웠으면(도는 지우기는 끝나기를 기다린다) [다시 시도] 는 아무것도 하지 않는다 —
/// 없는 줄이라 실패할 뿐이고, 뒷정리는 지운 쪽이 이미 했다.
///
/// 다시 시도가 성공했을 때 할 일은 [onRetried] 로 준다(목록 무효화 · 시트 닫기 …). 확인창을 거친 첫 요청의 뒷정리와 같은 일이다.
///
/// [error] 는 첫 요청이 던진 것이다. 응답을 못 받은 것([isUnconfirmedSave])이면 실패 띠가 아니라 [onUnconfirmed](다시 받기) +
/// [unconfirmedMessage] 한 문장만 띄운다 — [다시 시도] 를 주면 두 번 처리된다. 다시 시도가 응답을 못 받아도 같다.
/// [unconfirmedMessage] · [onUnconfirmed] 는 필수다(보통 `unconfirmedWriteText(l, kind)` · 목록 무효화).
void showConfirmFailSnackbar(
  PSnackbarApi? snack, {
  Object? error,
  required String message,
  required String retryLabel,
  List<RowRef> rows = const [],
  required Future<void> Function() retry,
  RetryRecheck? recheck,
  VoidCallback? onRetried,
  required String unconfirmedMessage,
  required VoidCallback onUnconfirmed,
}) {
  if (error != null && isUnconfirmedSave(error)) {
    // 다시 받기는 띠가 없어도 한다(호스트 밖이어도 목록은 서버 값으로 맞춘다)
    onUnconfirmed();
    snack?.show(message: unconfirmedMessage, tone: PSnackbarTone.critical);
    return;
  }
  if (snack == null) return;
  snack.show(
    message: message,
    tone: PSnackbarTone.critical,
    action: PSnackbarAction(
      label: retryLabel,
      onPressed: () {
        unawaited(() async {
          if (await DeletedRows.anyGone(rows)) return;
          var grew = false;
          try {
            grew = recheck != null && await readBeforeRetry(recheck.grew);
            if (!grew) await retry();
          } catch (e) {
            if (isUnconfirmedSave(e)) {
              // 다시 시도의 응답을 못 받았다 — 또 [다시 시도] 를 주지 않는다(두 번 처리 방지)
              onUnconfirmed();
              snack.show(
                message: unconfirmedMessage,
                tone: PSnackbarTone.critical,
              );
              return;
            }
            showConfirmFailSnackbar(
              snack,
              message: message,
              retryLabel: retryLabel,
              rows: rows,
              retry: retry,
              recheck: recheck,
              onRetried: onRetried,
              unconfirmedMessage: unconfirmedMessage,
              onUnconfirmed: onUnconfirmed,
            );
            return;
          }
          if (grew && !recheck._onScreen) {
            snack.show(
              message: recheck.leftMessage,
              tone: PSnackbarTone.critical,
            );
            return;
          }
          if (grew && !await recheck.askAgain()) return;
          onRetried?.call();
        }());
      },
    ),
  );
}
