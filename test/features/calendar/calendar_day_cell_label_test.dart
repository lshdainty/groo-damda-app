// 달력 날짜 칸의 낭독 — "{날짜}, {일정 수}". QA 앱 238: en 이 "Tue, Dec 15, 0" 으로 읽혔다(calEventTotalCount en 이 "{count}" 뿐).
// en 은 0 "No events" · 1 "1 event" · 그 밖 "N events"(숫자와 낱말 사이 U+00A0). ko 는 0 을 "일정 없음"(en "No events" 와 같은 뜻 —
// 디자인시스템 판정 2026-12-16), 1 이상은 웹과 같은 "일정 N개"(규칙 ① 같은 것은 한 이름 — 디자인시스템 판정 2026-12-18, 옛 "N건").
// 웹도 같은 칸을 "{date}, 일정 N개" · "{date}, 일정 없음" · "{date}, No events" 로 읽는다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_event.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_grid.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import '../../support/pin_format_now.dart';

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
  pinFormatNow(DateTime(2026, 12, 15));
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

  testWidgets('한국어 — 0 "일정 없음" · 1 이상 "일정 N개"', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, 'ko');
    expect(_cellLabel(tester, '12월 15일 (화)'), '12월 15일 (화), 일정 없음');
    expect(_cellLabel(tester, '12월 16일 (수)'), '12월 16일 (수), 일정 1개');
    expect(_cellLabel(tester, '12월 17일 (목)'), '12월 17일 (목), 일정 3개');
    handle.dispose();
  });

  // 웹 ko — groo-damda-front i18n/translations.csv 의 calendar:monthView.cellLabel_one · cellLabel_other("{{date}}, 일정 {{count}}개")
  // · cellLabelEmpty("{{date}}, 일정 없음") 에서 날짜 앞머리 "{{date}}, " 를 뺀 몫. 한쪽을 바꾸면 다른 쪽도 같이 바꾼다.
  const webKoCount = '일정 {{count}}개';
  const webKoEmpty = '일정 없음';

  test('ko 칸 낭독의 일정 수가 웹과 같은 꼴이다(자리 표기만 {{count}} ↔ {count})', () {
    final ko =
        jsonDecode(File('lib/l10n/app_ko.arb').readAsStringSync())
            as Map<String, dynamic>;
    final value = ko['calEventTotalCount'] as String;
    String? form(String sel) => RegExp(
      '${RegExp.escape(sel)}\\{((?:[^{}]|\\{[^{}]*\\})*)\\}',
    ).firstMatch(value)?.group(1);
    expect(form('=0'), webKoEmpty);
    expect(form('other'), webKoCount.replaceAll('{{count}}', '{count}'));
  });
}
