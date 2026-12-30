// 일정 줄 시각 글 — 하루 안의 시각 일정은 시각만, 여러 날에 걸친 시각 일정은 날짜까지("12월 15일 오후 3:00~12월 16일 오전 11:00",
// 웹 eventLineParts 와 같다 — 규칙 ①). 보이는 글(shown)은 두 끝을 날짜 구간 덩어리로 묶어([joinDateRange]) 기호 뒤에서 먼저 꺾는다.
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show Intl;

import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_event.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_event_text.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

import '../../support/pin_format_now.dart';

CalendarEvent _event(String start, String end, {bool allDay = false}) =>
    CalendarEvent(
      rowId: 1,
      title: '여행',
      startDate: start,
      endDate: end,
      isAllDay: allDay ? 'Y' : 'N',
    );

void main() {
  pinFormatNow(DateTime(2026, 12, 15));
  setUpAll(() => initializeDateFormatting('en'));
  tearDown(() => Intl.defaultLocale = null);

  test('ko — 하루 안은 시각만, 여러 날은 날짜 + 시각', () async {
    Intl.defaultLocale = 'ko';
    final l = await AppLocalizations.delegate.load(const Locale('ko'));
    expect(
      eventTimeText(l, _event('2026-12-15T15:00:00', '2026-12-15T17:00:00')),
      '오후 3:00~오후 5:00',
    );
    final multi = _event('2026-12-15T15:00:00', '2026-12-16T11:00:00');
    expect(eventTimeText(l, multi), '12월 15일 오후 3:00~12월 16일 오전 11:00');
    final shown = eventTimeText(l, multi, shown: true);
    expect(
      shown,
      '12월\u00a015일\u00a0오후\u00a03:00~12월\u00a016일\u00a0오전\u00a011:00',
    );
    // 기호 뒤가 끊는 자리 — 날짜 구간 덩어리
    expect(keepAll(shown), contains('~\u200b1'));
    expect(withoutJoiners(keepAll(shown)), shown);
  });

  test('en — 날짜 + 시각은 joinDateTime("at"), 기호는 en dash', () async {
    Intl.defaultLocale = 'en';
    final l = await AppLocalizations.delegate.load(const Locale('en'));
    expect(
      eventTimeText(l, _event('2026-12-15T15:00:00', '2026-12-15T17:00:00')),
      '3:00\u00a0PM\u20135:00\u00a0PM',
    );
    final multi = _event('2026-12-15T15:00:00', '2026-12-16T11:00:00');
    expect(
      eventTimeText(l, multi),
      'Dec 15 at 3:00\u00a0PM\u2013Dec 16 at 11:00\u00a0AM',
    );
    expect(
      keepAll(eventTimeText(l, multi, shown: true)),
      contains('\u2013\u200bD'),
    );
  });

  // 구간에 올해가 아닌 날이 하나라도 있으면 양쪽 날짜에 모두 연도(date-picker.md "칸에 들어가는 값") — 어느 해에 보든 같다
  group('해가 걸린 구간', () {
    final cases = [
      (
        '해를 넘는 종일',
        _event('2026-12-30T00:00:00', '2027-01-02T00:00:00', allDay: true),
        const [2026, 2027, 2028],
        '종일 · 2026년 12월 30일~2027년 1월 2일',
        'All day · Dec 30, 2026–Jan 2, 2027',
      ),
      (
        '해를 넘는 시각',
        _event('2026-12-30T15:00:00', '2027-01-02T11:00:00'),
        const [2026, 2027, 2028],
        '2026년 12월 30일 오후 3:00~2027년 1월 2일 오전 11:00',
        'Dec 30, 2026 at 3:00 PM–Jan 2, 2027 at 11:00 AM',
      ),
      (
        '같은 해지만 올해가 아닌 종일(같은 달)',
        _event('2026-10-19T00:00:00', '2026-10-21T00:00:00', allDay: true),
        const [2025, 2027],
        '종일 · 2026년 10월 19일~2026년 10월 21일',
        'All day · Oct 19, 2026–Oct 21, 2026',
      ),
      (
        '같은 해지만 올해가 아닌 시각(같은 달)',
        _event('2026-10-19T15:00:00', '2026-10-21T11:00:00'),
        const [2025, 2027],
        '2026년 10월 19일 오후 3:00~2026년 10월 21일 오전 11:00',
        'Oct 19, 2026 at 3:00 PM–Oct 21, 2026 at 11:00 AM',
      ),
      (
        '올해 같은 달 종일 — 뒤는 일만(그대로)',
        _event('2026-10-19T00:00:00', '2026-10-21T00:00:00', allDay: true),
        const [2026],
        '종일 · 10월 19일~21일',
        'All day · Oct 19–21',
      ),
      (
        '올해 달을 넘는 종일(그대로)',
        _event('2026-10-30T00:00:00', '2026-11-02T00:00:00', allDay: true),
        const [2026],
        '종일 · 10월 30일~11월 2일',
        'All day · Oct 30–Nov 2',
      ),
      (
        '올해가 아닌 하루 — 구간에 날짜가 없다(그대로)',
        _event('2026-10-19T15:00:00', '2026-10-19T17:00:00'),
        const [2026, 2027],
        '오후 3:00~오후 5:00',
        '3:00 PM–5:00 PM',
      ),
    ];
    for (final (name, event, years, ko, en) in cases) {
      for (final year in years) {
        for (final (lang, want) in [('ko', ko), ('en', en)]) {
          test('$name · $year년에 봄 · $lang', () async {
            formatNow = () => DateTime(year, 6, 15);
            Intl.defaultLocale = lang;
            final l = await AppLocalizations.delegate.load(Locale(lang));
            String plain(String s) => s.replaceAll('\u00a0', ' ');
            expect(plain(eventTimeText(l, event)), want);
            final shown = eventTimeText(l, event, shown: true);
            expect(plain(shown), want, reason: '보이는 글도 같은 글');
            // 날짜가 든 구간은 기호 뒤가 끊는 자리, 기호 앞은 붙는다
            if (!name.startsWith('올해가 아닌 하루')) {
              final sep = rangeSeparator();
              expect(keepAll(shown), contains('$sep\u200b'));
              expect(shown, isNot(contains(' $sep')));
            }
          });
        }
      }
    }
  });
}
