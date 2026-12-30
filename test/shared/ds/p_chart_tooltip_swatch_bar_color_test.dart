// 툴팁 네모는 짚은 막대의 색을 따른다 — 일별 순저축은 음수인 날 막대가 빨강이므로 네모도 빨강(디자인시스템 판정 17, 열지도 툴팁
// 네모가 그 칸의 색인 것과 같은 방식). barColor 를 쓰는 예산 차트도 함께 맞는다.
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';

const _values = [-1007553945.0, 120000.0, -30000.0, 86000.0];

Widget _host(Widget chart) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 400, child: chart),
    ),
  ),
);

Widget _netSavings() => PBarChart(
  label: '일별 순저축',
  categories: const ['1일', '2일', '3일', '4일'],
  series: const [
    PChartSeries(
      key: 'savings',
      label: '순저축',
      color: PChartColor.blue,
      values: _values,
    ),
  ],
  barColor: (i, c) => _values[i] < 0 ? c.chartRed : c.chartBlue,
);

Color _swatch(WidgetTester tester) {
  final box = tester.widget<Container>(
    find.byKey(const ValueKey('chart-tooltip-swatch')),
  );
  return (box.decoration! as BoxDecoration).color!;
}

/// [i] 번째 막대 칸의 가운데.
Offset _slot(WidgetTester tester, int i, int n) {
  final r = tester.getRect(find.byType(BarChart));
  final plotLeft = r.left + 48; // 세로 눈금 자리를 넉넉히 건너뛴다
  final slot = (r.right - plotLeft) / n;
  return Offset(plotLeft + slot * (i + 0.5), r.center.dy);
}

void main() {
  testWidgets('음수인 날을 짚으면 툴팁 네모가 그 막대 색(빨강)', (tester) async {
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(_netSavings()));
    await tester.pump(const Duration(seconds: 1));
    await tester.tapAt(_slot(tester, 2, 4));
    await tester.pump();
    expect(find.text('3일'), findsWidgets);
    expect(_swatch(tester), PColors.light.chartRed, reason: '음수 막대는 빨강');
    await tester.tapAt(_slot(tester, 1, 4));
    await tester.pump();
    expect(_swatch(tester), PColors.light.chartBlue, reason: '0 이상은 파랑');
  });

  testWidgets('barColor 가 없으면 계열 색 그대로', (tester) async {
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        const PBarChart(
          label: '주별',
          categories: ['1주', '2주'],
          series: [
            PChartSeries(
              key: 'a',
              label: '지출',
              color: PChartColor.green,
              values: [100, 200],
            ),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tapAt(_slot(tester, 0, 2));
    await tester.pump();
    expect(_swatch(tester), PColors.light.chartGreen);
  });
}
