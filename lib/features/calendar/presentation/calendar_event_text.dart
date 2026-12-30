import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/core/format/format_locale.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_event.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/meta_separator.dart';

/// rrule → 반복 글(편집 폼 `_rruleToRecurrence` 와 같은 매핑). 반복이 아니면 null, 다섯 밖 규칙은 원문 그대로.
String? eventRepeatLabel(AppLocalizations l, String? rrule) {
  if (rrule == null || rrule.isEmpty) return null;
  if (rrule.contains('FREQ=DAILY')) return l.calRepeatDaily;
  if (rrule.contains('FREQ=WEEKLY')) return l.calRepeatWeekly;
  if (rrule.contains('FREQ=MONTHLY')) return l.calRepeatMonthly;
  if (rrule.contains('FREQ=YEARLY')) return l.calRepeatYearly;
  return rrule;
}

/// 일정 줄 설명 첫 조각 — 종일 "종일"(이어지는 종일은 "종일 · 10월 10일~11일"), 그 밖 "오전 10:00~오후 12:00"(여러 날이면
/// "12월 15일 오후 3:00~12월 16일 오전 11:00" — 구간 기호는 붙여 쓰고 로케일 문구, DESIGN.desk.md 날짜).
/// 구간에 올해가 아닌 날이 하나라도 있으면 양쪽 날짜에 모두 연도를 적는다([dateRangeNeedsYear] — "종일 · 2026년 12월 30일~2027년 1월 2일").
/// [shown] — 보이는 글. 여러 날 구간을 [joinDateRange] 로 묶어 기호 뒤에서 먼저 꺾는다(웹 `eventLineDetailNode` 의 `DateRangeText`).
/// 읽는 이름은 [shown] 없이 부른 글이다.
String eventTimeText(
  AppLocalizations l,
  CalendarEvent e, {
  bool shown = false,
}) {
  final s = e.start;
  final end = e.end;
  final withYear = dateRangeNeedsYear(s, end);
  String day(DateTime d) => withYear ? fullDate(d) : monthDay(d);
  if (e.isAllDayBool) {
    final sd = DateTime(s.year, s.month, s.day);
    final ed = DateTime(end.year, end.month, end.day);
    if (!ed.isAfter(sd)) return l.calAllDay;
    // 올해 같은 달이면 끝 날짜는 일만 — ko "10월 25일~27일" · en "Oct 25–27"(웹 · 스펙과 같다)
    final endText = !withYear && sd.month == ed.month
        ? (localeIsEn() ? '${ed.day}' : '${ed.day}일')
        : day(ed);
    final range = shown
        ? joinDateRange(day(sd), rangeSeparator(), endText)
        : '${day(sd)}${rangeSeparator()}$endText';
    return '${l.calAllDay}$metaSeparator$range';
  }
  // 하루 안의 시각 일정은 시각만, 여러 날에 걸친 시각 일정은 날짜까지 — "12월 15일 오후 3:00~12월 16일 오전 11:00"(웹
  // eventLineParts 와 같다, 규칙 ①). 날짜가 든 구간은 날짜 구간처럼 기호 뒤에서 먼저 꺾는다([joinDateRange])
  if (s.year == end.year && s.month == end.month && s.day == end.day) {
    return '${timeOfDay12(s)}${rangeSeparator()}${timeOfDay12(end)}';
  }
  // 날짜 + 시각은 joinDateTime 으로 잇는다(International 날짜 표 — en "Dec 15 at 3:00 PM")
  final from = joinDateTime(day(s), timeOfDay12(s));
  final to = joinDateTime(day(end), timeOfDay12(end));
  return shown
      ? joinDateRange(from, rangeSeparator(), to)
      : '$from${rangeSeparator()}$to';
}
