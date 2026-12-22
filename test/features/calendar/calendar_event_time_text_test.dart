// 일정 줄 시각 글 — 하루 안의 시각 일정은 시각만, 여러 날에 걸친 시각 일정은 날짜까지("12월 15일 오후 3:00~12월 16일 오전 11:00",
// 웹 eventLineParts 와 같다 — 규칙 ①). 보이는 글(shown)은 두 끝을 날짜 구간 덩어리로 묶어([joinDateRange]) 기호 뒤에서 먼저 꺾는다.
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show Intl;

import 'package:groo_damda_app/features/calendar/domain/calendar_event.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_event_text.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

CalendarEvent _event(String start, String end, {bool allDay = false}) =>
    CalendarEvent(
      rowId: 1,
      title: '여행',
      startDate: start,
      endDate: end,
      isAllDay: allDay ? 'Y' : 'N',
    );

void main() {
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
}
