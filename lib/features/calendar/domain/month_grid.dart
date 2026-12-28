/// 달 격자에 보이는 첫 날 ~ 마지막 날 — 일요일 시작, 앞뒤 이웃 달 칸 포함(5주 달은 5줄).
///
/// 일정 · 공휴일을 받는 범위이자 줄 번호를 세는 범위다. 이웃 달 칸의 일정도 이번 달과 같게 읽힌다(DESIGN.md — 월 격자의
/// 이웃 달은 숫자만 fg-disabled). 웹 `getMonthGridRange` 와 같다.
({DateTime first, DateTime last}) monthGridRange(int year, int month) {
  final lead = DateTime(year, month).weekday % 7;
  final daysInMonth = DateTime(year, month + 1, 0).day;
  final weeks = ((lead + daysInMonth) / 7).ceil();
  return (
    first: DateTime(year, month, 1 - lead),
    last: DateTime(year, month, weeks * 7 - lead),
  );
}

/// 'YYYY-MM-DD'.
String calendarDateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
