import 'dart:async';

/// 이 앱에서 마지막으로 한 거래 쓰기 — 저장했으면 그 금액, 지웠으면 지움.
///
/// 거래를 저장한 뒤 뜬 안내의 [다시 시도] 처럼 **나중에** 그 거래를 다시 보는 자리가, 그 사이 같은 거래를 또 저장하거나
/// 지웠는지 알려고 읽는다(더치페이 따라 바꾸기 — QA 승인 9 후속). 거래 하나를 받아 오는 API 가 없어 쓰는 곳
/// ([ExpenseRepository] 의 수정 · 고쳐 쓰기 · 삭제)이 남긴다. 다른 기기에서 한 쓰기는 모른다.
sealed class ExpenseLatestWrite {
  const ExpenseLatestWrite();

  static final Map<int, ExpenseLatestWrite> _latest = {};

  /// 저장(수정 · 고쳐 쓰기로 생긴 새 거래)한 뒤의 금액
  static void noteSaved(int rowId, int amount) =>
      _latest[rowId] = ExpenseSaved(amount);

  /// 지운 거래(고쳐 쓰기로 사라진 옛 거래 포함)
  static void noteDeleted(int rowId) => _latest[rowId] = const ExpenseDeleted();

  static final Map<int, Future<void>> _deleting = {};

  /// 지우는 요청 [run] 을 한다 — 끝날 때까지 [deleteSettled] 가 기다린다
  static Future<T> whileDeleting<T>(int rowId, Future<T> Function() run) async {
    final done = Completer<void>();
    _deleting[rowId] = done.future;
    try {
      return await run();
    } finally {
      if (identical(_deleting[rowId], done.future)) _deleting.remove(rowId);
      done.complete();
    }
  }

  /// 도는 삭제 요청이 있으면 끝날 때까지(성공이든 실패든) 기다린다 — 그 뒤 [of] 가 지금 상태다
  static Future<void> deleteSettled(int rowId) async => _deleting[rowId];

  /// 마지막 쓰기 — 이 앱에서 쓴 적이 없으면 null
  static ExpenseLatestWrite? of(int rowId) => _latest[rowId];
}

final class ExpenseSaved extends ExpenseLatestWrite {
  const ExpenseSaved(this.amount);
  final int amount;
}

final class ExpenseDeleted extends ExpenseLatestWrite {
  const ExpenseDeleted();
}
