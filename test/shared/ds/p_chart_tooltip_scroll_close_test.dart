// 선 · 막대 · 도넛 툴팁은 화면이 밀리면 닫는다 — 떠 있는 층은 상단 바보다 위라 따라가게 두면 바를 덮는다(디자인시스템 판정,
// 앱 열지도와 같은 동작). 다른 곳을 짚으면 이미 닫히므로(onTapOutside) 새로 달라지는 것은 차트 위에서 시작한 스크롤이다.
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';

final _tip = find.byKey(const ValueKey('chart-tooltip'));

Widget _host(Widget chart, ScrollController scroll) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: MediaQuery(
    data: const MediaQueryData(size: Size(400, 800), disableAnimations: true),
    child: Scaffold(
      body: ListView(
        controller: scroll,
        children: [
          const SizedBox(height: 120, child: Text('위')),
          SizedBox(width: 360, child: chart),
          const SizedBox(height: 1600, child: Text('아래')),
        ],
      ),
    ),
  ),
);

const _series = [
  PChartSeries(
    key: 'a',
    label: '수입',
    color: PChartColor.blue,
    values: [4200000, 120000, 86000],
  ),
  PChartSeries(
    key: 'b',
    label: '지출',
    color: PChartColor.red,
    values: [310000, 450000, 280000],
  ),
];

final _charts = <String, (Widget, Finder)>{
  '선': (
    const PLineChart(label: '추이', categories: ['1', '2', '3'], series: _series),
    find.byType(LineChart),
  ),
  '막대': (
    const PBarChart(label: '주별', categories: ['1', '2', '3'], series: _series),
    find.byType(BarChart),
  ),
  '도넛': (
    const PDonutChart(
      label: '카테고리',
      slices: [
        PDonutSlice(
          key: 'a',
          label: '식비',
          amount: 700,
          color: PChartColor.blue,
        ),
        PDonutSlice(
          key: 'b',
          label: '교통',
          amount: 300,
          color: PChartColor.green,
        ),
      ],
    ),
    find.byType(PieChart),
  ),
};

/// 툴팁을 띄울 자리 — 도넛은 고리 위(가운데 구멍은 조각이 아니다).
Offset _tapPoint(WidgetTester tester, Finder chart, String name) {
  final r = tester.getRect(chart);
  return name == '도넛' ? r.center - Offset(0, r.height * 0.42) : r.center;
}

void main() {
  for (final MapEntry(key: name, value: (chart, finder)) in _charts.entries) {
    testWidgets('$name — 툴팁을 띄우고 화면을 밀면 닫힌다', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(_host(chart, scroll));
      await tester.pump(const Duration(seconds: 1));
      await tester.tapAt(_tapPoint(tester, finder, name));
      await tester.pump();
      expect(_tip, findsOneWidget);
      scroll.jumpTo(40);
      await tester.pump();
      expect(_tip, findsNothing, reason: '밀리면 닫는다');
    });

    testWidgets('$name — 차트 위에서 시작한 스크롤도 닫는다', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(_host(chart, scroll));
      await tester.pump(const Duration(seconds: 1));
      final at = _tapPoint(tester, finder, name);
      await tester.tapAt(at);
      await tester.pump();
      expect(_tip, findsOneWidget);
      // 차트 위에서 위로 밀어 화면을 내린다
      await tester.dragFrom(at, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(0), reason: '화면이 밀렸다');
      expect(_tip, findsNothing, reason: '차트 위에서 시작한 스크롤도 닫는다');
    });
  }

  testWidgets('밀리지 않으면 툴팁은 남는다(손을 떼도 남는다)', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final (chart, finder) = _charts['선']!;
    await tester.pumpWidget(_host(chart, scroll));
    await tester.pump(const Duration(seconds: 1));
    await tester.tapAt(_tapPoint(tester, finder, '선'));
    await tester.pump(const Duration(seconds: 2));
    expect(_tip, findsOneWidget);
  });
}
