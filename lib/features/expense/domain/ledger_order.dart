import 'package:flutter/foundation.dart' show mergeSort;

import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';

/// 목록에 함께 놓이는 한 줄 — 거래 또는 이체. 이체는 지출 · 수입이 아니므로 거래로 억지로 옮기지 않고 그리는 단계에서만 합친다.
sealed class LedgerItem {
  const LedgerItem();

  /// 차례를 정하는 시각(ISO). 이체도 시각이 있어 거래와 같은 기준으로 섞인다.
  String get at;
}

class LedgerExpense extends LedgerItem {
  const LedgerExpense(this.expense);
  final Expense expense;

  @override
  String get at => expense.expenseDate ?? '';
}

class LedgerTransfer extends LedgerItem {
  const LedgerTransfer(this.transfer);
  final AssetTransfer transfer;

  @override
  String get at => transfer.transferDate ?? '';
}

/// 거래와 이체를 최근 시각부터 — 웹 `groupLedgerByDay` 와 같은 차례. 같은 시각이면 거래가 먼저이고, 거래끼리 · 이체끼리는 받은
/// 차례 그대로다(`List.sort` 는 같은 값의 차례를 지키지 않아 [mergeSort] 를 쓴다).
List<LedgerItem> ledgerItems(
  Iterable<Expense> expenses,
  Iterable<AssetTransfer> transfers,
) {
  final items = <LedgerItem>[
    for (final e in expenses) LedgerExpense(e),
    for (final t in transfers) LedgerTransfer(t),
  ];
  mergeSort(items, compare: (a, b) => b.at.compareTo(a.at));
  return items;
}
