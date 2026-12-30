// 막대 차트의 짚는 자리는 막대가 아니라 그 칸 전체다(chart.md 동작 표 "터치로 짚음"). 칸의 왼쪽 끝부터 오른쪽 끝까지 · 막대 위아래
// 빈자리까지 어디를 눌러도 그 칸이 짚힌다. 앞서는 라이브러리의 여유(막대 가장자리에서 칸 절반)가 옆 칸과 겹치고 앞 칸이 이겨,
// 막대 왼쪽 약 40% 를 누르면 전날이 떴다(2026-12-30 확인).
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';

import '../../support/offline_shot.dart';
import '../../support/plain_text.dart';

const _outside = ValueKey('outside');

Widget _host(Widget chart) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  // 툴팁은 떠 있는 층(Overlay)에 그려진다 — 그림에 함께 담으려고 길잡이째 감싼다
  builder: (context, child) =>
      RepaintBoundary(key: offlineShotKey, child: child),
  home: Scaffold(
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(key: _outside, height: 80, width: 360),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: chart,
        ),
      ],
    ),
  ),
);

PChartSeries _s(
  String key,
  List<double?> values, {
  PChartColor color = PChartColor.blue,
  bool weak = false,
}) => PChartSeries(
  key: key,
  label: key,
  color: color,
  weak: weak,
  values: values,
);

/// 앱에서 막대 차트를 쓰는 꼴 전부.
final Map<String, PBarChart Function()> _shapes = {
  // 통계 추이 "일별 순저축" — 30 일, 음수 · 0 인 날이 섞인다
  '일별 순저축(음수 · 0)': () => PBarChart(
    label: 'daily',
    height: 180,
    categories: [for (var d = 1; d <= 30; d++) '12. $d.'],
    barColor: (i, c) => i % 7 == 6 ? c.chartBlue : c.chartRed,
    series: [
      _s('순저축', [
        for (var d = 1; d <= 30; d++)
          d % 5 == 0 ? 0 : (d % 7 == 0 ? 240000 : -30000.0 * (1 + d % 4)),
      ]),
    ],
  ),
  // 높은 막대 하나의 양옆 — 옆 칸을 높은 막대의 키 안에서 눌러도 누른 날이 짚힌다(웹에서 나온 꼴)
  '높은 막대 양옆이 낮은 날': () => PBarChart(
    label: 'tall',
    height: 180,
    categories: [for (var d = 1; d <= 30; d++) '12. $d.'],
    series: [
      _s('지출', [for (var d = 1; d <= 30; d++) d == 15 ? 1000000 : 1000.0 * d]),
    ],
  ),
  '월별 순저축(모두 0 이상)': () => PBarChart(
    label: 'monthly',
    height: 180,
    categories: [for (var m = 1; m <= 12; m++) '$m월'],
    series: [
      _s('순저축', [for (var m = 1; m <= 12; m++) m == 1 ? 0 : 100000.0 * m]),
    ],
  ),
  '카테고리 월별 추이(쌓은 셋)': () => PBarChart(
    label: 'cat',
    height: 180,
    stacked: true,
    categories: const ['7월', '8월', '9월', '10월', '11월', '12월'],
    series: [
      _s('외식', const [30, 0, 20, 10, 30, 40]),
      _s('카페', const [10, 0, 20, 10, 0, 40], color: PChartColor.orange),
      _s('교통', const [10, 0, 0, 10, 30, 40], color: PChartColor.green),
    ],
  ),
  '고정 · 변동(쌓은 둘)': () => PBarChart(
    label: 'fixed',
    height: 200,
    stacked: true,
    categories: const ['10월', '11월', '12월'],
    series: [
      _s('고정', const [30, 0, 20]),
      _s('변동', const [10, 0, 20], color: PChartColor.orange),
    ],
  ),
  '기간 비교(나란한 둘)': () => PBarChart(
    label: 'compare',
    height: 180,
    categories: const ['월', '화', '수', '목', '금', '토', '일'],
    series: [
      _s('이번 달', const [30, 0, 20, 10, 30, 40, 0]),
      _s('지난달', const [10, 20, 0, 10, 0, 40, 0], weak: true),
    ],
  ),
  '예산(축 없음 · 빈 달)': () => PBarChart(
    label: 'budget',
    height: 180,
    showValueAxis: false,
    referenceLines: const [100],
    categories: const ['10월', '11월', '12월'],
    barLabel: (i, v) => '${v.round()}%',
    tooltipFooter: (i) => [(name: '지출', value: '1,000원')],
    series: [
      _s('한도 대비', const [40, null, 112]),
    ],
  ),
  '막대 하나': () => PBarChart(
    label: 'one',
    height: 180,
    categories: const ['12월'],
    series: [
      _s('순저축', const [10]),
    ],
  ),
};

final _tip = find.byType(PChartTooltip);

/// 막대를 그리는 자리(축 글 빼고) — fl_chart 의 그림 상자.
Rect _plot(WidgetTester tester) {
  final box =
      find
              .descendant(
                of: find.byType(BarChart),
                matching: find.byElementPredicate(
                  (e) =>
                      e is RenderObjectElement &&
                      e.renderObject.runtimeType.toString() == 'RenderBarChart',
                ),
              )
              .evaluate()
              .single
              .renderObject!
          as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

String? _head(WidgetTester tester) => _tip.evaluate().isEmpty
    ? null
    : plainOf(tester.widget<PChartTooltip>(_tip).head ?? '');

/// 가리킴 선이 선 칸 — 없으면 null.
int? _crossSlot(WidgetTester tester, Rect plot, int n) {
  final line = find.byKey(const ValueKey('chart-crosshair'));
  if (line.evaluate().isEmpty) return null;
  return ((tester.getCenter(line).dx - plot.left) / plot.width * n).floor();
}

Future<void> _close(WidgetTester tester) async {
  await tester.tap(find.byKey(_outside), warnIfMissed: false);
  await tester.pump();
  expect(_tip, findsNothing);
}

Future<void> _pump(WidgetTester tester, PBarChart chart) async {
  tester.view.physicalSize = const Size(402, 480);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_host(chart));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(loadOfflineShotFonts);

  for (final MapEntry(key: name, value: build) in _shapes.entries) {
    testWidgets('$name — 칸의 어디를 눌러도 그 칸이 짚힌다', (tester) async {
      final chart = build();
      await _pump(tester, chart);
      final plot = _plot(tester);
      final n = chart.categories.length;
      final slot = plot.width / n;
      final wrong = <String>[];
      for (var i = 0; i < n; i++) {
        for (final fx in [0.02, 0.2, 0.35, 0.5, 0.65, 0.8, 0.98]) {
          for (final fy in [0.03, 0.5, 0.97]) {
            await _close(tester);
            await tester.tapAt(
              Offset(plot.left + slot * (i + fx), plot.top + plot.height * fy),
            );
            await tester.pump();
            // 짚힌 칸 — 세로 점선이 서는 칸
            final at = _crossSlot(tester, plot, n);
            if (at != i) wrong.add('${chart.categories[i]} @$fx,$fy → $at');
            // 툴팁도 그 칸 것이다. 값이 하나도 없는 칸(한도 없는 달)은 점선만 서고 툴팁은 뜨지 않는다
            final empty = chart.series.every((s) => s.values[i] == null);
            expect(
              _head(tester),
              at == null || empty ? isNull : chart.categories[at],
            );
          }
        }
      }
      expect(wrong, isEmpty);
    });
  }

  testWidgets('옆으로 끌면 손가락이 든 칸으로 옮겨 가고, 그림 밖으로 나가면 끝 칸에 남는다', (tester) async {
    final chart = _shapes['일별 순저축(음수 · 0)']!();
    await _pump(tester, chart);
    final plot = _plot(tester);
    final slot = plot.width / 30;
    Offset at(double i) => Offset(plot.left + slot * i, plot.center.dy);
    final g = await tester.startGesture(at(5.5));
    await g.moveTo(at(10.5));
    await tester.pump();
    for (final i in [12, 13, 20, 29]) {
      await g.moveTo(at(i + 0.1));
      await tester.pump();
      expect(_head(tester), chart.categories[i]);
    }
    await g.moveTo(Offset(plot.right + 15, plot.center.dy));
    await tester.pump();
    expect(_head(tester), chart.categories.last);
    await g.up();
    await tester.pump();
    expect(_head(tester), chart.categories.last, reason: '손을 떼도 남는다');
  });

  testWidgets('길게 눌러도 그 칸이 짚히고, 누른 채 옮기면 따라간다', (tester) async {
    final chart = _shapes['일별 순저축(음수 · 0)']!();
    await _pump(tester, chart);
    final plot = _plot(tester);
    final slot = plot.width / 30;
    Offset at(double i) => Offset(plot.left + slot * i, plot.center.dy);
    final g = await tester.startGesture(at(14.1));
    await tester.pump(const Duration(milliseconds: 700));
    expect(_head(tester), chart.categories[14]);
    await g.moveTo(at(3.1));
    await tester.pump();
    expect(_head(tester), chart.categories[3]);
    await g.up();
    await tester.pump();
    expect(_head(tester), chart.categories[3]);
  });

  testWidgets('그림 — 17 일 칸의 왼쪽을 눌렀을 때', (tester) async {
    await _pump(tester, _shapes['일별 순저축(음수 · 0)']!());
    final plot = _plot(tester);
    final at = Offset(plot.left + plot.width / 30 * 16.2, plot.center.dy);
    await tester.tapAt(at);
    await tester.pump();
    expect(_head(tester), '12. 17.');
    await offlineShot(tester, 'bar_slot_tap');
  });
}
