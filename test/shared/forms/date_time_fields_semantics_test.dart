// 날짜 칸 · 시각 칸 짝의 읽는 이름(groo-design #336 time-picker.md 접근성 "날짜 칸 · 시각 칸 짝").
//
// 잠그는 것
//   · 보이는 라벨("거래 일시")은 두 칸을 감싼 묶음(Semantics container)의 이름이다 — 칸의 이름이 아니다
//   · 짝이 하나면 칸은 "날짜" · "시각" + 값(en "Date" · "Time"), 한 폼에 짝이 여럿이면 짝 라벨을 앞에 붙인 "시작 날짜" · "종료 시각"
//   · "시간" 낱말을 쓰지 않는다(예전 시각 칸은 "거래 일시 시간" — 스펙 사이트 DateTimeRow 의 `${label} 시간`)
// 값은 칸에 보이는 글 그대로 PInputButton 이 이어 읽는다 — VoiceOver 는 "날짜, 12월 22일 (화), 버튼" 으로 읽는다.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/forms/date_time_fields.dart';

typedef _Pair = ({String label, String date, String time});

Future<void> _pump(
  WidgetTester tester,
  String lang,
  List<_Pair> Function(AppLocalizations l) pairs,
) async {
  tester.view.physicalSize = const Size(390, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(lang),
      home: Scaffold(
        body: Builder(
          builder: (context) {
            final l = AppLocalizations.of(context);
            return Column(
              children: [
                for (final p in pairs(l))
                  DateTimeFields(
                    label: p.label,
                    dateName: p.date,
                    timeName: p.time,
                    dateText: lang == 'ko' ? '12월 22일 (화)' : 'Tue, Dec 22',
                    timeText: lang == 'ko' ? '오후 1:35' : '1:35 PM',
                    onDate: () {},
                    onTime: () {},
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

/// 칸마다 (묶음 이름, 칸 이름, 값) — 묶음 이름은 칸을 품은 가장 가까운 이름 있는 semantics
List<(String, String, String)> _names(WidgetTester tester) {
  final out = <(String, String, String)>[];
  for (final key in ['date-time-fields-date', 'date-time-fields-time']) {
    final finder = find.byKey(ValueKey(key));
    for (var i = 0; i < finder.evaluate().length; i++) {
      // 칸의 버튼 node — 칸 위젯 맨 위 상자는 묶음 쪽 node 에 속하므로 칸 안의 button Semantics 를 집는다
      final node = tester.getSemantics(
        find
            .descendant(
              of: finder.at(i),
              matching: find.byWidgetPredicate(
                (w) => w is Semantics && w.properties.button == true,
              ),
            )
            .first,
      );
      final data = node.getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      SemanticsNode? up = node.parent;
      while (up != null && up.getSemanticsData().label.isEmpty) {
        up = up.parent;
      }
      out.add((up?.getSemanticsData().label ?? '', data.label, data.value));
    }
  }
  // 차례는 날짜 칸들(위 → 아래) 다음 시각 칸들
  return out;
}

void main() {
  group('짝 하나(매매 거래 일시)', () {
    List<_Pair> trade(AppLocalizations l) => [
      (
        label: l.tradeDateTime,
        date: l.tradeDateFieldName,
        time: l.tradeTimeFieldName,
      ),
    ];

    testWidgets('ko — 묶음 "거래 일시", 칸 "날짜" · "시각"', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, 'ko', trade);
      expect(_names(tester), [
        ('거래 일시', '날짜', '12월 22일 (화)'),
        ('거래 일시', '시각', '오후 1:35'),
      ]);
      handle.dispose();
    });

    testWidgets('en — 묶음 "Trade date", 칸 "Date" · "Time"', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, 'en', trade);
      expect(_names(tester), [
        ('Trade date', 'Date', 'Tue, Dec 22'),
        ('Trade date', 'Time', '1:35 PM'),
      ]);
      handle.dispose();
    });

    testWidgets('"시간" 낱말을 쓰지 않는다', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, 'ko', trade);
      for (final (group, name, _) in _names(tester)) {
        expect(group, isNot(contains('시간')));
        expect(name, isNot(contains('시간')));
      }
      handle.dispose();
    });
  });

  group('짝 여럿(시작 · 종료) — 칸 이름에 짝 라벨을 앞에 붙인다', () {
    List<_Pair> range(AppLocalizations l) => [
      (
        label: l.calStartDate,
        date: l.calFormStartDay,
        time: l.calFormStartTime,
      ),
      (label: l.calEndDate, date: l.calFormEndDay, time: l.calFormEndTime),
    ];

    testWidgets('ko — "시작 날짜" · "종료 시각"', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, 'ko', range);
      expect(_names(tester), [
        ('시작', '시작 날짜', '12월 22일 (화)'),
        ('종료', '종료 날짜', '12월 22일 (화)'),
        ('시작', '시작 시각', '오후 1:35'),
        ('종료', '종료 시각', '오후 1:35'),
      ]);
      handle.dispose();
    });

    testWidgets('en — "Start date" · "End time"', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, 'en', range);
      expect(_names(tester), [
        ('Start', 'Start date', 'Tue, Dec 22'),
        ('End', 'End date', 'Tue, Dec 22'),
        ('Start', 'Start time', '1:35 PM'),
        ('End', 'End time', '1:35 PM'),
      ]);
      handle.dispose();
    });
  });
}
