import 'package:groo_damda_app/features/calendar/domain/calendar_event.dart';
import 'package:groo_damda_app/features/calendar/domain/user_calendar.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

/// 일정 상세의 [수정] · [삭제] 를 보일 사람인가(I-09b 7) — 서버 규칙 그대로(`CalendarEventServiceImpl.validateEventOwnership`):
/// **그 일정 캘린더의 내 권한이 OWNER · EDIT**. 권한은 캘린더에 걸린다 — 읽기 전용(READ)이면 내가 만든 일정이라도
/// 버튼이 없다(2026-11-24 사용자 결정).
///
/// 캘린더 목록을 아직 못 받았거나(불러오는 중 · 실패) 그 캘린더를 못 찾으면 권한을 모르는 것이다 — 버튼을 그리지 않는다
/// (떴다 사라지지 않게). 공휴일은 [CalendarEvent] 가 아니라 이 길에 오지 않는다.
bool canEditCalendarEvent({
  required CalendarEvent event,
  required List<UserCalendar>? calendars,
}) {
  final calendarId = event.calendarRowId;
  if (calendarId == null || calendars == null) return false;
  for (final c in calendars) {
    if (c.rowId == calendarId) return c.canWrite;
  }
  return false;
}

/// [to] 까지 남은 날 수 — 달력 날짜로 센다(시각은 보지 않는다). 서머타임으로 하루가 23시간인 날도 하루가 되게 UTC 로 뺀다.
int _daysUntil(DateTime to, DateTime today) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(today.year, today.month, today.day)).inDays;

/// 일정의 마지막 날 — 종료일. 종료가 그날 0시인 시각 일정은 전날까지다.
DateTime calendarLastDay(CalendarEvent e) {
  final s = e.start;
  final end = e.end;
  final first = DateTime(s.year, s.month, s.day);
  final midnight = !e.isAllDayBool && end.hour == 0 && end.minute == 0;
  final last = DateTime(end.year, end.month, midnight ? end.day - 1 : end.day);
  return last.isBefore(first) ? first : last;
}

/// 배지가 세는 날 수 — 오늘 0, 지난 날은 음수(웹 `eventDday` 와 같은 규칙, 반복 일정은 연 회차의 시작 · 종료).
/// 시작 전 · 시작 당일은 시작일까지, 마지막 날([calendarLastDay])이 지났으면 그날부터 센다. 그 사이는 시작일부터 센다.
int calendarDday(CalendarEvent e, DateTime today) {
  final sinceLast = _daysUntil(calendarLastDay(e), today);
  return sinceLast < 0 ? sinceLast : _daysUntil(e.start, today);
}

/// D-day 배지의 글 — "D-DAY" · "D-3" · "5일 지남".
String calendarDdayLabel(AppLocalizations l, int dday) => dday == 0
    ? l.calDetailDday
    : (dday > 0 ? l.calDetailDdayLeft(dday) : l.calDetailDdayPast(-dday));

/// 임박(오늘 ~ 3일 남음)이면 경고 톤, 그 밖(4일 이상 · 지남)은 중립(I-09b 공통 값 · 10-29 사용자 결정 — 홈 다가오는 일정과 같다).
bool calendarDdayImminent(int dday) => dday >= 0 && dday <= 3;

/// 종료 줄 뒤에 붙는 걸린 시간 — **같은 날 시각 일정만**. 종일 · 여러 날 · 0 분 이하는 null.
String? calendarDurationText(AppLocalizations l, CalendarEvent e) {
  if (e.isAllDayBool) return null;
  final s = e.start;
  final end = e.end;
  final sameDay =
      s.year == end.year && s.month == end.month && s.day == end.day;
  if (!sameDay) return null;
  final min = end.difference(s).inMinutes;
  if (min <= 0) return null;
  if (min < 60) return l.calDetailDurationM(min);
  return min % 60 == 0
      ? l.calDetailDurationH(min ~/ 60)
      : l.calDetailDurationHM(min ~/ 60, min % 60);
}
