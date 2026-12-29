import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

/// 내보내기 미리보기 셀 값 — 서버는 예/아니오를 true · false, 유형 · 상태 · 우선순위를 enum 이름으로 준다.
///
/// 다른 화면이 이미 쓰는 이름을 그대로 쓴다(같은 것은 한 이름). [kind] 는 서버 ExportCellKind.wire().
/// 글 칸(text) · 모르는 값은 그대로 둔다 — 결제수단은 사용자가 고칠 수 있는 글이다.
String exportCellText(AppLocalizations l, String kind, String value) {
  final text = switch ((kind, value)) {
    ('boolean', 'true') => l.commonYes,
    ('boolean', 'false') => l.commonNo,
    ('expenseType', 'INCOME') => l.expTypeIncome,
    ('expenseType', 'EXPENSE') => l.expTypeExpense,
    // 거래 내역에 이체 줄도 실린다(서버 유형 키 TRANSFER)
    ('expenseType', 'TRANSFER') => l.expTypeTransfer,
    ('assetType', 'BANK_ACCOUNT') => l.assetTypeBankAccount,
    ('assetType', 'SAVINGS') => l.assetTypeSavings,
    ('assetType', 'CASH') => l.assetTypeCash,
    ('assetType', 'CREDIT_CARD') => l.assetTypeCreditCard,
    ('assetType', 'CHECK_CARD') => l.assetTypeCheckCard,
    ('assetType', 'INVESTMENT') => l.assetTypeInvestment,
    ('assetType', 'LOAN') => l.assetTypeLoan,
    ('paymentMethod', 'CARD') => l.expPayCard,
    ('paymentMethod', 'CASH') => l.expPayCash,
    ('paymentMethod', 'TRANSFER') => l.expPayTransfer,
    ('paymentMethod', 'OTHER') => l.expPayOther,
    ('eventType', 'PERSONAL') => l.calEventTypePersonal,
    ('eventType', 'WORK') => l.calEventTypeWork,
    ('eventType', 'BIRTHDAY') => l.calEventTypeBirthday,
    ('eventType', 'HOLIDAY') => l.calEventTypeHoliday,
    ('todoType', 'TASK') => l.todoTypeTask,
    ('todoType', 'NOTE') => l.todoMemoTag,
    ('todoStatus', 'PENDING') => l.todoStatusPending,
    ('todoStatus', 'IN_PROGRESS') => l.todoStatusInProgress,
    ('todoStatus', 'COMPLETED') => l.todoStatusCompleted,
    ('todoPriority', 'HIGH') => l.todoPriorityImportant,
    ('todoPriority', 'MEDIUM') => l.todoPriorityMedium,
    ('todoPriority', 'LOW') => l.todoPriorityRelaxed,
    _ => null,
  };
  return text ?? value;
}
