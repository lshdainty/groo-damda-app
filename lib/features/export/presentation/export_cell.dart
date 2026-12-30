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

/// 줄 뒤 값이 되는 열 — 표마다 핵심 숫자 하나(거래의 금액 · 자산의 잔액 · 예산의 예산액). 이체의 수수료 · 받는 금액은 곁 숫자라 설명에 둔다.
const Set<String> exportValueColumns = {'amount', 'balance', 'budgetAmount'};

/// 설명 항목 글 — List 줄에는 열 머리가 없어, 이름 없이는 뜻을 알 수 없는 값(예 · 아니오 · 숫자 · 날짜)에 열 이름을 붙인다
/// ("환불 아니오" · "마감일 2026-12-25"). [named] 는 이름을 붙였는지 — 붙인 값은 이름과 값을 한 덩어리로 묶는다.
/// 이름을 붙이는 열은 웹(groo-damda-front `ExportPreviewList`)과 같다.
({String text, bool named}) exportTagText(
  AppLocalizations l,
  String key,
  String kind,
  String value,
) {
  // 이체 줄의 수수료 · 받는 금액은 이체 화면과 같은 이름을 붙인다
  if (key == 'fee') return (text: '${l.transferFeePrefix} $value', named: true);
  if (key == 'receivedAmount') {
    return (text: l.transferReceivedTag(value), named: true);
  }
  final text = exportCellText(l, kind, value);
  final name = switch (key) {
    'refunded' => l.exportColumnRefunded,
    'includedInTotal' => l.exportColumnIncludedInTotal,
    'amountHidden' => l.exportColumnAmountHidden,
    'pinned' => l.exportColumnPinned,
    'allDay' => l.exportColumnAllDay,
    'sortOrder' => l.exportColumnSortOrder,
    'createdAt' => l.exportColumnCreatedAt,
    'start' => l.exportColumnStart,
    'end' => l.exportColumnEnd,
    'dueDate' => l.exportColumnDueDate,
    'completedAt' => l.exportColumnCompletedAt,
    _ => null,
  };
  return name == null
      ? (text: text, named: false)
      : (text: '$name $text', named: true);
}
