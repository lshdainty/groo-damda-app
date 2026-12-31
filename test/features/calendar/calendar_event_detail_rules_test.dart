// I-09b 7 · 6 — 상세의 [수정][삭제] 를 보일 사람(서버 canEditOrDelete 와 같은 표) · D-day · 걸린 시간.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/features/calendar/domain/calendar_event.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_event_detail_rules.dart';
import 'package:groo_damda_app/features/calendar/domain/user_calendar.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

CalendarEvent _ev({
  int? user,
  int? calendar = 1,
  String start = '2026-10-29T10:00:00',
  String end = '2026-10-29T12:00:00',
  String allDay = 'N',
}) => CalendarEvent(
  rowId: 1,
  userRowId: user,
  title: '회의',
  startDate: start,
  endDate: end,
  isAllDay: allDay,
  calendarRowId: calendar,
);

UserCalendar _cal(String role) =>
    UserCalendar(rowId: 1, calendarName: '캘린더', myRole: role);

void main() {
  group('canEditCalendarEvent — 서버 규칙(그 캘린더의 소유자 · 편집)', () {
    bool can(CalendarEvent e, {List<UserCalendar>? cals}) =>
        canEditCalendarEvent(event: e, calendars: cals);

    test('읽기 전용 캘린더면 내가 만든 일정에도 버튼이 없다', () {
      expect(can(_ev(user: 7), cals: [_cal('READ')]), isFalse);
      expect(can(_ev(user: 9), cals: [_cal('READ')]), isFalse);
    });

    test('캘린더 권한이 편집 · 소유자면 있다', () {
      expect(can(_ev(user: 9), cals: [_cal('EDIT')]), isTrue);
      expect(can(_ev(user: 9), cals: [_cal('OWNER')]), isTrue);
    });

    test('권한을 모르는 동안(목록 없음 · 못 찾음)은 없다', () {
      expect(can(_ev(user: 7), cals: null), isFalse, reason: '불러오는 중 · 실패');
      expect(can(_ev(user: 9, calendar: 2), cals: [_cal('OWNER')]), isFalse);
      expect(can(_ev(user: 9, calendar: null), cals: [_cal('OWNER')]), isFalse);
    });
  });

  group('D-day', () {
    final today = DateTime(2026, 10, 29, 23, 59);

    int dday(
      String start,
      String end, {
      String allDay = 'N',
      DateTime? now,
      String? rrule,
    }) => calendarDday(
      _ev(start: start, end: end, allDay: allDay).copyWith(rrule: rrule),
      now ?? today,
    );

    test('시작 전 · 당일은 시작일 기준 · 시각은 보지 않는다', () {
      expect(dday('2026-10-29T00:01:00', '2026-10-29T01:00:00'), 0);
      expect(dday('2026-10-30T09:00:00', '2026-10-30T10:00:00'), 1);
      expect(dday('2026-10-29T10:00:00', '2026-11-02T10:00:00'), 0);
      expect(dday('2026-10-24T10:00:00', '2026-10-24T12:00:00'), -5);
    });

    test('여러 날 일정이 끝난 뒤는 종료일부터 센다', () {
      int at(int month, int day) => dday(
        '2026-12-30T00:00:00',
        '2027-01-02T23:59:59',
        allDay: 'Y',
        now: DateTime(month == 1 ? 2027 : 2026, month, day, 9),
      );
      expect(at(12, 28), 2);
      expect(at(12, 30), 0);
      expect(at(1, 3), -1);
      expect(at(1, 5), -3);
    });

    test('종료가 그날 0시인 시각 일정은 전날까지다 — 종일은 종료일 그대로', () {
      const s = '2026-10-26T22:00:00';
      expect(dday(s, '2026-10-28T00:00:00'), -2);
      expect(dday(s, '2026-10-28T00:01:00'), -1);
      expect(dday(s, '2026-10-28T00:00:00', allDay: 'Y'), -1);
    });

    test('시작과 종료가 같은 0시인 일정은 그날이다', () {
      expect(dday('2026-10-28T00:00:00', '2026-10-28T00:00:00'), -1);
    });

    test('반복은 연 회차의 시작 · 종료로 센다', () {
      expect(
        dday(
          '2026-10-20T10:00:00',
          '2026-10-22T10:00:00',
          rrule: 'FREQ=WEEKLY',
        ),
        -7,
      );
    });

    test('서머타임으로 하루가 23시간인 날도 하루로 센다', () {
      // 이 시험은 TZ=America/New_York 으로 돌릴 때 뜻이 있다(2026-03-08 은 23시간)
      expect(
        dday(
          '2026-03-09T09:00:00',
          '2026-03-09T10:00:00',
          now: DateTime(2026, 3, 8, 12),
        ),
        1,
      );
    });

    test('임박 = 오늘 ~ 3일 남음, 4일 이상 · 지난 날은 아니다(경계값)', () {
      expect(calendarDdayImminent(0), isTrue);
      expect(calendarDdayImminent(3), isTrue);
      expect(calendarDdayImminent(4), isFalse);
      expect(calendarDdayImminent(-1), isFalse);
    });

    test('글 — D-DAY · D-3 · 5일 지남', () async {
      final l = await AppLocalizations.delegate.load(const Locale('ko'));
      expect(calendarDdayLabel(l, 0), 'D-DAY');
      expect(calendarDdayLabel(l, 3), 'D-3');
      expect(calendarDdayLabel(l, -5), '5일 지남');
    });
  });

  group('걸린 시간 — 같은 날 시각 일정만', () {
    late AppLocalizations l;
    setUp(
      () async => l = await AppLocalizations.delegate.load(const Locale('ko')),
    );

    test('2시간 · 1시간 30분 · 45분', () {
      expect(calendarDurationText(l, _ev()), '2시간');
      expect(
        calendarDurationText(l, _ev(end: '2026-10-29T11:30:00')),
        '1시간 30분',
      );
      expect(calendarDurationText(l, _ev(end: '2026-10-29T10:45:00')), '45분');
    });

    test('종일 · 여러 날 · 시작과 끝이 같은 일정은 없다', () {
      expect(calendarDurationText(l, _ev(allDay: 'Y')), isNull);
      expect(
        calendarDurationText(l, _ev(end: '2026-10-30T10:00:00')),
        isNull,
        reason: '여러 날',
      );
      expect(
        calendarDurationText(l, _ev(end: '2026-10-29T10:00:00')),
        isNull,
        reason: '0 분',
      );
    });
  });
}
