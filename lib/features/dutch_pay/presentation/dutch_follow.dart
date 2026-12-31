import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/core/async/running_by_id.dart';
import 'package:groo_damda_app/core/format/krw.dart';
import 'package:groo_damda_app/core/settings/mask_flags.dart';
import 'package:groo_damda_app/features/dutch_pay/application/dutch_pay_providers.dart';
import 'package:groo_damda_app/features/dutch_pay/domain/dutch_pay.dart';
import 'package:groo_damda_app/features/expense/data/expense_latest_write.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart'
    show PLoadingTiming;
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

/// 물음들이 서로 겹치지 않게 함께 보는 것
class _Follow {
  /// 도는 총액 바꾸기 요청(거래 번호마다) — 끝난 뒤에 목록을 받아야 바뀐 총액이 보인다
  final changes = RunningById();

  /// 떠 있는 확인창 — 거래가 달라도 한 번에 하나만 띄우므로 번호는 늘 [dialogId]
  final dialog = RunningById();
  static const dialogId = 0;

  /// 거래마다 마지막으로 물은 저장 — 저장 하나에 한 번만 묻는다
  final asked = <int, ExpenseLatestWrite>{};
}

final _followProvider = Provider((_) => _Follow());

/// [amount] 로 저장한 뒤 그 거래의 금액이 또 바뀌었거나 지워졌거나, 지금 금액을 모르나 — 그 금액으로는 묻지도 바꾸지도 않는다.
/// 금액을 바꾼 새 저장은 자기 물음을 스스로 띄운다.
bool _superseded(int rowId, int amount) =>
    switch (ExpenseLatestWrite.of(rowId)) {
      null => false,
      ExpenseSaved(amount: final now) => now != amount,
      ExpenseDeleted() || ExpenseUnknown() => true,
    };

/// 저장이 끝난 때부터 이만큼 지나도 더치페이 목록을 못 받았으면 안내를 띄운다 — 안내가 10초([PLoadingTiming.timeout]) 안에
/// **보이게** 2초를 남긴다. 안드로이드에서 잰 값(#856 뒤, 7번)으로 저장 응답부터 요청이 나가기까지 0.4~0.9초, 끊은 뒤 안내가
/// 보이기까지 0.2~0.8초라 가장 느린 것을 더하면 1.7초다. 웹도 같은 값이다(`use-ask-dutch-follow.ts` 의 `NOTICE_AFTER`).
///
/// 요청은 끊지 않는다 — 그 뒤에 답이 와도 묻는다([askDutchFollow]).
const Duration dutchFollowNoticeAfter = Duration(milliseconds: 8000);

/// 저장 직후 받기 시작한 더치페이 목록과 안내할 때 — [startDutchFollowList] 가 만들어 [askDutchFollow] 가 이어받는다
class DutchFollowList {
  DutchFollowList._(this.list) {
    _timer = Timer(dutchFollowNoticeAfter, _due.complete);
    // 받았으면 안내할 것이 없다
    list.then((_) => cancel(), onError: (Object _) {});
  }

  final Future<List<DutchPay>> list;
  final _due = Completer<void>();
  late final Timer _timer;

  /// 저장부터 [dutchFollowNoticeAfter] 가 지났는데 목록을 받지 못했다(아직 안 왔거나 실패했다). 받았으면 끝나지 않는다
  Future<void> get noticeDue => _due.future;

  void cancel() => _timer.cancel();
}

/// 거래가 저장된 바로 뒤 부른다 — 금액이 바뀌었으면 더치페이 목록을 받기 시작한다. 돌려준 것을 [askDutchFollow] 의 `started` 로 넘긴다.
///
/// 상세에서 고치면 그 달 거래 목록을 다시 받은 다음에야 상세로 돌아가 묻는다. 더치페이 목록을 그 뒤에 요청하면 저장부터 최대
/// 19.9초가 걸렸다 — 안내는 저장이 끝난 때부터 10초 안(연결 없음은 약 3초)이라 요청을 앞당긴다(디자인시스템 판정, 웹과 같게).
DutchFollowList? startDutchFollowList(
  ProviderContainer c, {
  required Expense before,
  required Expense after,
}) {
  if (before.amount == after.amount) return null;
  // 실패는 이어받은 askDutchFollow 가 말한다 — 그사이 시트가 사라져 이어받지 못하면 말할 자리가 없다
  return DutchFollowList._(_fetchList(c, before, after)..ignore());
}

/// 더치페이 목록 — 도는 총액 바꾸기가 끝난 뒤 받는다(고쳐 쓰기는 옛 번호로 도는 것도)
Future<List<DutchPay>> _fetchList(
  ProviderContainer c,
  Expense before,
  Expense after,
) async {
  final changes = c.read(_followProvider).changes;
  await changes.settled(before.rowId);
  await changes.settled(after.rowId);
  final repo = await c.read(dutchPayRepositoryProvider.future);
  return repo.list();
}

/// 거래 저장이 성공한 뒤 부른다 — [host] 는 시트가 닫혀도 남는 자리(`hostContextOf`).
///
/// 더치페이 목록은 저장 뒤 다시 받아 본다(고쳐 쓰기는 서버가 더치페이를 새 거래로 옮긴 뒤라야 보인다). 저장소로 바로 받아
/// 그 실패는 이 안내 하나로만 알린다 — 조회 실패 관찰자의 "새로 고치지 못했어요." 가 겹치지 않는다. 목록을 못 받으면
/// **저장 전에 받아 둔 목록**(거래 상세가 같은 목록을 받는다)으로 세 경우를 나눈다(디자인시스템 판정):
/// - 받아 둔 목록에 바꿀 더치페이가 있다 → "더치페이를 바꾸지 못했어요." + [다시 시도]
/// - 받아 둔 목록에 바꿀 것이 없다(더치페이 없음 · 모두 냄) → 이 안내는 띄우지 않는다. 화면의 목록을 다시 받게 해, 거래 상세가
///   그 목록을 그리는데 또 실패하면 "새로 고치지 못했어요." 가 규칙대로 뜬다(웹과 같다)
/// - 받아 둔 목록이 없다 → "더치페이를 불러오지 못했어요." + [다시 시도]
/// 고쳐 쓰기는 거래 번호가 바뀌므로 받아 둔 목록에서는 고치기 전 번호([before].rowId)로 찾는다.
///
/// [다시 시도]는 목록 받고 묻기부터, **거래의 지금 값으로** 한다 — 안내가 떠 있는 사이 같은 거래를 또 저장했으면 그 금액으로
/// 묻고, 지웠으면 묻지 않는다([ExpenseLatestWrite], QA 승인 9 후속 — 옛 금액으로 물어 거래와 더치페이 총액이 어긋났다).
/// 거래는 이미 저장됐다.
///
/// 거래를 쓰는 요청이 도는 중이면 끝난 뒤에 정한다 — 저장이 금액을 바꿨으면 그 저장이 스스로 묻고, 실패했으면 저장돼 있는
/// 금액으로 묻는다. 응답을 못 받아 서버 금액을 모르면 묻지 않는다. 확인창은 한 번에 하나, 저장 하나에 한 번이다.
///
/// [started] 는 저장 직후 받기 시작한 목록([startDutchFollowList]) — 첫 번은 또 요청하지 않고 그 결과를 이어받는다. [다시 시도]는
/// 늘 새로 받는다.
///
/// 저장부터 [dutchFollowNoticeAfter] 가 지나도 목록이 안 왔으면 먼저 안내한다. 요청은 제 한도까지 두어, 그 뒤에 답이 오면 안내를
/// 걷고 묻는다.
Future<void> askDutchFollow(
  BuildContext host,
  ProviderContainer c, {
  required Expense before,
  required Expense after,
  DutchFollowList? started,
}) async {
  if (before.amount == after.amount) return;
  // 다시 시도는 host 가 다시 그려진 뒤일 수 있다 — 스낵바 길 · 글은 미리 쥔다
  final snack = PSnackbar.maybeOf(host);
  final l = AppLocalizations.of(host);
  final follow = c.read(_followProvider);
  // 받아 둔 목록 — 아무도 받은 적이 없으면 읽지 않는다(읽으면 새로 받기 시작한다)
  final held = c.exists(dutchPayListProvider)
      ? c.read(dutchPayListProvider).value
      : null;

  // 받아 둔 목록에 바꿀 것이 없으면 null — 이 안내는 말하지 않는다
  final message = held == null
      ? l.dutchFollowLoadFailed
      : dutchFollowTargets(held, before.rowId, after.amount.abs()).isEmpty
      ? null
      : l.dutchFollowFailed;
  // 답을 기다리는 채 안내를 띄웠다
  var told = false;

  Future<void> look(int amount, {Future<List<DutchPay>>? list}) async {
    final to = amount.abs();
    final List<DutchPay> got;
    try {
      // 저장소로 바로 받는다 — 화면이 지켜보는 목록(dutchPayListProvider)을 다시 받게 하면 그 실패를 조회 실패 관찰자가
      // "새로 고치지 못했어요." 로 또 알렸다. 이 안내가 [다시 시도]로 떠 있는 동안 그 띠가 뒤에 줄 서 있다가, 다시 시도가
      // 성공한 뒤에 떴다(QA iOS). 못 받은 것은 아래 이 안내 하나로만 알린다
      got = await (list ?? _fetchList(c, before, after));
    } on Object catch (e) {
      await ExpenseLatestWrite.settled(after.rowId);
      if (_superseded(after.rowId, amount)) return;
      // 안내의 [다시 시도]가 실패했어도 그사이 늦게 온 첫 답으로 이미 물었으면 알리지 않는다
      final write = ExpenseLatestWrite.of(after.rowId);
      if (write != null && identical(follow.asked[after.rowId], write)) return;
      throw _ListReadFailed(e);
    }
    // 못 받았다고 알린 뒤에 답이 왔다 — 더는 맞지 않는 안내를 걷는다
    if (told && message != null && (snack?.isShowing(message) ?? false)) {
      snack?.dismiss();
    }
    // 받았으면 화면이 지켜보는 목록도 새로 받는다 — 고쳐 쓰기는 서버가 더치페이를 새 거래로 옮겼다
    c.invalidate(dutchPayListProvider);
    final targets = dutchFollowTargets(got, after.rowId, to);
    if (targets.isEmpty) return;
    // 목록을 받는 사이 그 거래를 또 저장했거나 지웠을 수도, 다른 확인창이 떠 있을 수도 있다
    while (ExpenseLatestWrite.isWriting(after.rowId) ||
        follow.dialog.contains(_Follow.dialogId)) {
      await ExpenseLatestWrite.settled(after.rowId);
      await follow.dialog.settled(_Follow.dialogId);
    }
    if (_superseded(after.rowId, amount) || !host.mounted) return;
    final write = ExpenseLatestWrite.of(after.rowId);
    if (write != null) {
      if (identical(follow.asked[after.rowId], write)) return;
      follow.asked[after.rowId] = write;
    }
    await follow.dialog.run(
      _Follow.dialogId,
      () => _ask(host, c, after: after, amount: amount, targets: targets),
    );
  }

  Future<void> retry() async {
    int? savedAmount() => switch (ExpenseLatestWrite.of(after.rowId)) {
      null => after.amount,
      ExpenseSaved(:final amount) => amount,
      ExpenseDeleted() || ExpenseUnknown() => null,
    };
    final pressed = savedAmount();
    await ExpenseLatestWrite.settled(after.rowId);
    final now = savedAmount();
    // 기다리는 사이 금액이 바뀌었으면 그 저장이 묻는다. 지웠거나 금액을 모르면 묻지 않는다
    if (now == null || now != pressed) return;
    await look(now);
  }

  void tell(String message) => showConfirmFailSnackbar(
    snack,
    message: message,
    retryLabel: l.actionRetry,
    retry: retry,
    // 읽기 실패는 "확인하지 못했어요" 가 아니다(_ListReadFailed 는 응답 못 받은 쓰기가 아니다) — 글은 자리만 채운다
    unconfirmedMessage: unconfirmedWriteText(l, WriteKind.save),
    onUnconfirmed: () => c.invalidate(dutchPayListProvider),
  );

  final first =
      started ?? startDutchFollowList(c, before: before, after: after)!;
  var ended = false;
  unawaited(
    first.noticeDue.then((_) async {
      await ExpenseLatestWrite.settled(after.rowId);
      if (ended || message == null || _superseded(after.rowId, after.amount)) {
        return;
      }
      told = true;
      tell(message);
    }),
  );
  try {
    await look(after.amount, list: first.list);
  } on _ListReadFailed {
    if (told) return;
    if (message == null) {
      // 이 안내가 말하지 않으니 화면의 목록도 다시 받는다 — 또 실패하면 공통 안내가 규칙대로 말한다
      c.invalidate(dutchPayListProvider);
      return;
    }
    tell(message);
  } finally {
    ended = true;
    first.cancel();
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
  required int amount,
  required List<DutchPay> targets,
}) async {
  final to = amount.abs();
  final l = AppLocalizations.of(host);
  final masked = c
      .read(maskFlagsProvider('ledger.txDetail'))
      .ofType(after.expenseType);
  Future<void> request() async {
    // 실패 안내의 [다시 시도]로 나중에 불릴 수도 있다 — 그 사이 거래 금액이 바뀌었으면 옛 금액을 보내지 않는다
    await ExpenseLatestWrite.settled(after.rowId);
    if (_superseded(after.rowId, amount)) return;
    final repo = await c.read(dutchPayRepositoryProvider.future);
    await c
        .read(_followProvider)
        .changes
        .run(
          after.rowId,
          () => repo.retotalBySourceExpense(
            sourceExpenseRowId: after.rowId,
            totalAmount: to,
            silent: true,
          ),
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
