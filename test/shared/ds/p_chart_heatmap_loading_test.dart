// 열지도 loading(groo-design #305) — 칸만 스켈레톤(모서리 4), 라벨 · 요일 머리는 실제 글(라벨 열 폭이 값이 온 뒤와 같다).
// 기다리는 열지도는 보조 기술에 숨기고(ExcludeSemantics) 칸에는 누름 · 툴팁이 없다. 값이 온 뒤 → 다시 기다림(재조회)이면 떠 있던
// 툴팁을 닫는다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';

import '../../support/real_fonts.dart';

const _rows = [
  PHeatmapRow(key: 'am', label: 'Afternoon', sub: '2–6 PM'),
  PHeatmapRow(key: 'pm', label: 'Lunch', sub: '10 AM–2 PM'),
];
const _cols = [
  PHeatmapColumn(key: 'a', label: 'Mo'),
  PHeatmapColumn(key: 'b', label: 'We'),
  PHeatmapColumn(key: 'c', label: 'Sa'),
];
const _values = <List<double?>>[
  [1000, 2000, null],
  [3000, 4000, 5000],
];

Widget _host({required bool loading}) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('en'),
  home: Scaffold(
    body: Padding(
      padding: const EdgeInsets.only(top: 120),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 327,
          child: PHeatmap(
            label: 'heat',
            rows: _rows,
            columns: _cols,
            values: loading ? const [] : _values,
            loading: loading,
          ),
        ),
      ),
    ),
  ),
);

double _labelColumn(WidgetTester tester) =>
    tester.getTopLeft(find.byKey(const ValueKey('chart-heatmap-cell-0-0'))).dx -
    tester.getTopLeft(find.byKey(const ValueKey('chart-heatmap'))).dx -
    kHeatGap;

final _tip = find.byType(PChartTooltip);

void main() {
  setUpAll(loadRealFonts);

  testWidgets('loading — 칸만 스켈레톤(모서리 4) · 라벨 · 요일은 그대로 · 보조 기술에 숨김 · 누름 없음', (
    tester,
  ) async {
    await tester.pumpWidget(_host(loading: false));
    final loadedCol = _labelColumn(tester);
    await tester.pumpWidget(_host(loading: true));
    expect(_labelColumn(tester), loadedCol);
    expect(loadedCol, greaterThan(kHeatLabelColumn));
    for (var r = 0; r < 2; r++) {
      expect(
        tester.widget<Text>(find.byKey(ValueKey('chart-heatmap-row-$r'))).data,
        _rows[r].label,
      );
      for (var c = 0; c < 3; c++) {
        final cell = tester.widget(
          find.byKey(ValueKey('chart-heatmap-cell-$r-$c')),
        );
        expect(cell, isA<PSkeleton>());
        expect((cell as PSkeleton).radius, PSkeletonRadius.r4);
      }
    }
    for (var c = 0; c < 3; c++) {
      expect(
        tester
            .widget<Text>(find.byKey(ValueKey('chart-heatmap-column-$c')))
            .data,
        _cols[c].label,
      );
    }
    // 그림 이름이 없고 보조 기술에 숨긴다
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('chart-heatmap')),
        matching: find.byWidgetPredicate(
          (w) => w is ExcludeSemantics && w.excluding,
        ),
      ),
      findsWidgets,
    );
    expect(find.bySemanticsLabel('heat'), findsNothing);
    // 칸을 눌러도 툴팁이 없다
    await tester.tap(find.byKey(const ValueKey('chart-heatmap-cell-1-1')));
    await tester.pump();
    expect(_tip, findsNothing);
  });

  testWidgets('값이 온 뒤 → 다시 기다림(재조회)이면 떠 있던 툴팁을 닫는다', (tester) async {
    await tester.pumpWidget(_host(loading: false));
    await tester.tap(find.byKey(const ValueKey('chart-heatmap-cell-1-1')));
    await tester.pump();
    expect(_tip, findsOneWidget);
    await tester.pumpWidget(_host(loading: true));
    await tester.pump();
    expect(_tip, findsNothing);
    expect(tester.takeException(), isNull);
    // 다시 값이 와도 저절로 뜨지 않는다
    await tester.pumpWidget(_host(loading: false));
    await tester.pump();
    expect(_tip, findsNothing);
  });
}
