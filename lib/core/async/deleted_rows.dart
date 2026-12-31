import 'package:groo_damda_app/core/async/running_by_id.dart';

/// 지우면 [DeletedRows] 에 남는 줄의 종류. 거래는 `ExpenseLatestWrite`, 이체는 이체 상세가 맡는다.
enum RowKind {
  asset,
  assetTrade,
  budget,
  calendar,
  calendarEvent,
  calendarLabel,
  calendarMember,
  cardBilling,
  category,
  dutchPay,
  file,
  memo,
  memoTag,
  notification,
  preset,
  recurring,
  savingGoal,
  todo,
  todoTag,
  watchGroup,
}

typedef RowRef = (RowKind kind, int rowId);

/// 이 앱에서 지운 줄 — 나중에 눌린 [다시 시도] 가 없는 줄로 요청해 거짓 실패 띠를 또 띄우지 않게 먼저 묻는다.
///
/// 지우는 저장소 메서드가 [whileDeleting] 으로 감싼다. 번호는 다시 쓰이지 않으므로 지운 표시는 그대로 둔다 — 나간 캘린더만
/// 다시 참여할 수 있어 [restored] 로 되돌린다. 다른 기기에서 지운 것은 모른다. 웹 `deleted-rows.ts` 와 같다.
abstract final class DeletedRows {
  static final _deleted = <RowRef>{};
  static final _deleting = {
    for (final kind in RowKind.values) kind: RunningById(),
  };

  /// 줄을 지우는 요청 [run] 을 한다 — 성공하면 지운 것으로 남긴다
  static Future<T> whileDeleting<T>(
    RowKind kind,
    int rowId,
    Future<T> Function() run,
  ) => _deleting[kind]!.run(rowId, () async {
    final result = await run();
    _deleted.add((kind, rowId));
    return result;
  });

  /// 지웠던 줄이 다시 생겼다
  static void restored(RowKind kind, int rowId) =>
      _deleted.remove((kind, rowId));

  /// 도는 지우기가 끝난 뒤 보아 [rows] 가운데 이미 지운 줄이 있는가
  static Future<bool> anyGone(Iterable<RowRef> rows) async {
    var gone = false;
    for (final row in rows) {
      await _deleting[row.$1]!.settled(row.$2);
      gone = gone || _deleted.contains(row);
    }
    return gone;
  }
}
