import 'package:groo_damda_app/core/async/running_by_id.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';

/// 이 앱에서 마지막으로 한 거래 쓰기 — 저장했으면 그 금액, 지웠으면 지움, 응답을 못 읽었으면 모름.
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

  static final _writes = RunningById();

  /// 거래를 쓰는 요청(저장 · 고쳐 쓰기 · 삭제) [run] 을 한다 — 끝날 때까지 [settled] 가 기다린다
  static Future<T> whileWriting<T>(int rowId, Future<T> Function() run) =>
      _writes.run(rowId, () async {
        try {
          return await run();
        } on ApiException catch (e) {
          if (e.code == kApiNoResponseCode || e.code == kApiParseErrorCode) {
            _latest[rowId] = const ExpenseUnknown();
          }
          rethrow;
        }
      });

  /// 도는 쓰기가 있으면 모두 끝날 때까지 기다린다 — 그 뒤 [of] 가 지금 상태다
  static Future<void> settled(int rowId) => _writes.settled(rowId);

  /// 도는 쓰기가 끝난 뒤 보아 이 앱이 이미 지운 거래인가 — 나중에 눌린 [다시 시도] 가 없는 거래로 요청하지 않게 먼저 묻는다
  static Future<bool> isDeleted(int rowId) async {
    await settled(rowId);
    return of(rowId) is ExpenseDeleted;
  }

  static bool isWriting(int rowId) => _writes.contains(rowId);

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

/// 보낸 쓰기의 응답을 읽지 못했다 — 서버에 어떤 금액이 남았는지 · 지워졌는지 모른다
final class ExpenseUnknown extends ExpenseLatestWrite {
  const ExpenseUnknown();
}
