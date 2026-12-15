// 달력 날짜 칸의 낭독 — "{날짜}, {일정 수}". QA 앱 238: en 이 "Tue, Dec 15, 0" 으로 읽혔다(calEventTotalCount en 이 "{count}" 뿐).
// en 은 0 "No events" · 1 "1 event" · 그 밖 "N events"(숫자와 낱말 사이 U+00A0). ko 는 지금 꼴 그대로 — 0 도 "0건" 으로 읽는다
// (그래서 en 도 0 을 빼지 않고 "No events" 로 읽는다. 웹도 빈 칸을 "{date}, no events" 로 읽는다).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_event.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_grid.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

CalendarEvent _ev(int id, int day) => CalendarEvent(
  rowId: id,
  title: '일정$id',
  calendarRowId: 1,
  startDate: '2026-12-${day.toString().padLeft(2, '0')}T09:00:00',
  endDate: '2026-12-${day.toString().padLeft(2, '0')}T10:00:00',
  calendarColor: '#2c70bf',
);

Future<void> _pump(WidgetTester tester, String lang) async {
  Intl.defaultLocale = lang;
  addTearDown(() => Intl.defaultLocale = null);
  tester.view.physicalSize = const Size(360, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(lang),
      home: Scaffold(
        body: SingleChildScrollView(
          child: CalendarMonthGrid(
            month: DateTime(2026, 12),
            events: [_ev(1, 16), _ev(2, 17), _ev(3, 17), _ev(4, 17)],
            holidays: const {},
            onDayTap: (_) {},
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// 칸 노드의 이름 — 칸은 이름 하나로 읽히고(excludeSemantics) 그 앞은 날짜다.
String _cellLabel(WidgetTester tester, String datePrefix) => tester
    .getSemantics(
      find.bySemanticsLabel(RegExp('^${RegExp.escape(datePrefix)}, ')),
    )
    .label;

void main() {
  testWidgets('영어 — 0 "No events" · 1 "1 event" · 3 "3 events"', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, 'en');
    expect(_cellLabel(tester, 'Tue, Dec 15'), 'Tue, Dec 15, No events');
    expect(_cellLabel(tester, 'Wed, Dec 16'), 'Wed, Dec 16, 1 event');
    expect(_cellLabel(tester, 'Thu, Dec 17'), 'Thu, Dec 17, 3 events');
    handle.dispose();
  });

  testWidgets('한국어 — 지금 꼴 그대로("0건" 도 읽는다)', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, 'ko');
    expect(_cellLabel(tester, '12월 15일 (화)'), '12월 15일 (화), 0건');
    expect(_cellLabel(tester, '12월 16일 (수)'), '12월 16일 (수), 1건');
    expect(_cellLabel(tester, '12월 17일 (목)'), '12월 17일 (목), 3건');
    handle.dispose();
  });
}
