import 'package:groo_damda_app/features/expense/domain/expense_category.dart';

/// 카테고리 고르기의 한 묶음 — 제목은 최상위 카테고리 [top] 의 이름, 그 아래 고르는 줄 [items].
class CategoryPickGroup {
  const CategoryPickGroup({required this.top, required this.items});

  final ExpenseCategory top;
  final List<ExpenseCategory> items;
}

/// 카테고리 고르기 목록의 묶음 나누기 — 거래 추가 · 수정, 반복, 프리셋, 거래 나누기가 모두 이것을 쓴다. [kind] 종류의 최상위마다
/// 한 묶음을 사용자가 정한 차례(`sortOrder`) 그대로 둔다:
/// - 하위가 있는 최상위 — 제목 아래 하위 줄들(최상위 자신은 고를 수 없다 — 서버 `EXPENSE_CATEGORY_NOT_LEAF`).
/// - 하위가 없는 최상위 — 제목 아래 같은 이름의 고르는 줄 하나(제목 "여행" + 줄 "여행"). 한데 모으거나 위로 올리지 않는다.
/// 그 종류의 최상위가 없으면 빈 목록이다.
List<CategoryPickGroup> categoryPickGroups(
  List<ExpenseCategory> all,
  String? kind,
) {
  final inKind = [
    for (final cat in all)
      if (cat.expenseType == kind) cat,
  ]..sort((a, b) => (a.sortOrder ?? 0).compareTo(b.sortOrder ?? 0));
  List<ExpenseCategory> itemsOf(ExpenseCategory top) {
    final kids = [
      for (final cat in inKind)
        if (cat.parentRowId == top.rowId) cat,
    ];
    return kids.isEmpty ? [top] : kids;
  }

  return [
    for (final top in inKind)
      if (top.parentRowId == null)
        CategoryPickGroup(top: top, items: itemsOf(top)),
  ];
}
