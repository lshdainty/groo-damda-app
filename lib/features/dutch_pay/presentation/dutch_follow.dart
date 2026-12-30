import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/core/format/krw.dart';
import 'package:groo_damda_app/core/settings/mask_flags.dart';
import 'package:groo_damda_app/features/dutch_pay/application/dutch_pay_providers.dart';
import 'package:groo_damda_app/features/dutch_pay/domain/dutch_pay.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';
import 'package:groo_damda_app/shared/ui/confirm_fail_snackbar.dart';

/// 거래 금액을 고친 뒤 "더치페이도 바꿀까요?" (QA 안드 판단 7 · 사용자 결정 5).
///
/// 묻는 때는 거래 저장이 **성공한 뒤** — 금액이 바뀌었고 그 거래로 만든 **정산이 안 끝난** 더치페이의 총액이 새 금액과 다를
/// 때만. 정산이 끝난 건(완료)은 금액을 바꿔도 그대로 두고 묻지도 않는다 — 끝난 것뿐이면 확인창을 띄우지 않고, 섞였으면 문구의
/// 건수 · 이미 낸 사람도 안 끝난 것 기준이다. 고쳐 쓰기로
/// 저장한 때도 같다(서버가 더치페이를 새 거래로 옮겨 둔다, D13). [그대로 두기](neutralWeak) · [바꾸기](neutralSolid) —
/// 지우는 일이 아니라 critical 이 아니다. 뒤로 가기 · `Esc` 는 그대로 두기. 바꾸기가 실패하면 확인창을 닫고 스낵바(거래는 이미 저장됐다).

/// 물을 더치페이 — 이 거래로 만든 것 중 정산이 안 끝났고 총액이 새 금액과 다른 것. 비면 묻지 않는다.
List<DutchPay> dutchFollowTargets(
  List<DutchPay> list,
  int expenseRowId,
  int to,
) => [
  for (final d in list)
    if (d.sourceExpenseRowId == expenseRowId &&
        !d.isSettled &&
        d.totalAmount != to)
      d,
];

/// 이미 낸 사람 — 결제자는 빼고 센다(결제자는 갚을 게 없다). 여러 더치페이면 모두 더한다.
int paidOthersCount(List<DutchPay> targets) => targets.fold(
  0,
  (n, d) => n + d.participants.where((p) => !p.isPayer && p.isPaid).length,
);

/// 확인창 설명 — 하나면 이름 · 바뀌기 전 · 뒤 총액, 여럿이면 건수 · 뒤 총액. 이미 낸 사람이 있으면 한 문장을 잇는다.
/// 금액은 거래 상세와 같은 카드 · 종류로 가린다([masked]).
String dutchFollowMessage(
  AppLocalizations l, {
  required List<DutchPay> targets,
  required int to,
  required bool masked,
}) {
  final toText = krwSigned(to, masked, unit: true);
  final body = targets.length == 1
      ? l.dutchFollowBodyOne(
          targets.first.title,
          krwSigned(targets.first.totalAmount, masked, unit: true),
          toText,
        )
      : l.dutchFollowBodyMany(targets.length, toText);
  final paid = paidOthersCount(targets);
  return paid > 0 ? '$body ${l.dutchFollowPaidNote(paid)}' : body;
}

/// 거래 저장이 성공한 뒤 부른다 — [host] 는 시트가 닫혀도 남는 자리(`hostContextOf`).
///
/// 더치페이 목록은 저장 뒤 다시 받아 본다(고쳐 쓰기는 서버가 더치페이를 새 거래로 옮긴 뒤라야 보인다). 목록을 못 받으면 조용히
/// 끝내지 않는다 — 더치페이가 옛 금액으로 남으니 바꾸기 실패와 같은 스낵바 + [다시 시도]를 띄우고, 다시 시도는 목록 받고
/// 묻기부터 한다(QA 승인 9). 거래는 이미 저장됐다.
Future<void> askDutchFollow(
  BuildContext host,
  ProviderContainer c, {
  required Expense before,
  required Expense after,
}) async {
  if (before.amount == after.amount) return;
  final to = after.amount.abs();
  // 다시 시도는 host 가 다시 그려진 뒤일 수 있다 — 스낵바 길 · 글은 미리 쥔다
  final snack = PSnackbar.maybeOf(host);
  final l = AppLocalizations.of(host);

  Future<void> look() async {
    final List<DutchPay> list;
    try {
      c.invalidate(dutchPayListProvider);
      list = await c.read(dutchPayListProvider.future);
    } on Object catch (e) {
      throw _ListReadFailed(e);
    }
    final targets = dutchFollowTargets(list, after.rowId, to);
    if (targets.isEmpty || !host.mounted) return;
    await _ask(host, c, after: after, to: to, targets: targets);
  }

  try {
    await look();
  } on _ListReadFailed {
    showConfirmFailSnackbar(
      snack,
      message: l.dutchFollowFailed,
      retryLabel: l.actionRetry,
      retry: look,
      // 읽기 실패는 "확인하지 못했어요" 가 아니다(_ListReadFailed 는 응답 못 받은 쓰기가 아니다) — 글은 자리만 채운다
      unconfirmedMessage: unconfirmedWriteText(l, WriteKind.save),
      onUnconfirmed: () => c.invalidate(dutchPayListProvider),
    );
  }
}

/// 더치페이 목록을 못 받았다 — 읽기라 다시 해도 되므로, 응답을 못 받은 쓰기([isUnconfirmedSave])와 갈라 늘 [다시 시도] 를 준다
class _ListReadFailed implements Exception {
  const _ListReadFailed(this.cause);
  final Object cause;
}

/// 물을 것이 있을 때의 확인창 — [바꾸기] 는 그 거래로 만든 안 끝난 더치페이의 총액을 새 금액으로 바꾼다
Future<void> _ask(
  BuildContext host,
  ProviderContainer c, {
  required Expense after,
  required int to,
  required List<DutchPay> targets,
}) async {
  final l = AppLocalizations.of(host);
  final masked = c
      .read(maskFlagsProvider('ledger.txDetail'))
      .ofType(after.expenseType);
  Future<void> request() async {
    final repo = await c.read(dutchPayRepositoryProvider.future);
    await repo.retotalBySourceExpense(
      sourceExpenseRowId: after.rowId,
      totalAmount: to,
      silent: true,
    );
    c.invalidate(dutchPayListProvider);
    try {
      await c.read(dutchPayListProvider.future);
    } on Object {
      // 바꾸기는 끝났다 — 화면은 보던 목록을 그대로 둔다
    }
  }

  await askConfirmThenRequest(
    host,
    title: l.dutchFollowTitle,
    description: dutchFollowMessage(
      l,
      targets: targets,
      to: to,
      masked: masked,
    ),
    cancelLabel: l.dutchFollowKeep,
    actionLabel: l.dutchFollowUpdate,
    destructive: false,
    request: request,
    failedMessage: l.dutchFollowFailed,
    retryLabel: l.actionRetry,
    kind: WriteKind.save,
    onUnconfirmed: () => c.invalidate(dutchPayListProvider),
  );
}
