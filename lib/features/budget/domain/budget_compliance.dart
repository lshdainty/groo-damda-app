/// 예산 사용률(0~100 단위, 반올림 전) — 총 예산 · 최근 6개월 이행률이 모두 이 한 식으로 센다.
///
/// 반올림은 표기([formatProgress])에서 한 번만 한다. 이행률이 서버가 소수 첫째 자리로 미리 반올림한 값을
/// 받아 또 반올림하던 때는 2,173,950 / 3,000,000(72.465%)이 총 예산 72% · 이행률 73% 로 갈렸다(QA 12-25 F9).
/// 웹 `budgetUsedPercent` 와 같은 식이다.
double budgetUsedPercent(num spent, num limit) => (spent / limit) * 100;

/// 백엔드 `ExpenseBudgetApiDto.ComplianceMonthResponse` 매핑 — 한 달의 한도 · 지출(원). 퍼센트는 서버가 싣지 않는다.
class BudgetComplianceMonth {
  const BudgetComplianceMonth({
    required this.year,
    required this.month,
    required this.totalLimit,
    required this.totalSpent,
  });

  final int year;
  final int month;
  final int totalLimit;
  final int totalSpent;

  /// 한도 대비 사용률 — 한도가 없으면 null(빈 자리로 그린다).
  double? get usedPercent =>
      totalLimit > 0 ? budgetUsedPercent(totalSpent, totalLimit) : null;

  factory BudgetComplianceMonth.fromJson(Map<String, dynamic> json) {
    return BudgetComplianceMonth(
      year: (json['year'] as num).toInt(),
      month: (json['month'] as num).toInt(),
      totalLimit: (json['totalLimit'] as num?)?.toInt() ?? 0,
      totalSpent: (json['totalSpent'] as num?)?.toInt() ?? 0,
    );
  }
}
