// 차트 툴팁은 떠 있는 층(chart.yaml tooltip zIndex 200 — z-floating)이다. 큰 글자에서 툴팁이 차트 상자보다 길어져도 차트 뒤
// 내용(홈 "이번 달 지출" 줄 · 통계 "저축률" 구획 · 자산 "Accounts" 줄)이 그 위에 그려지면 안 된다(QA iOS a78a31f0 N5).
// 이름 낱말("Expense")은 금액이 이름 옆에 못 서면 금액이 다음 줄로 내려가 줄 전체를 받으므로 낱말 안에서 꺾이지 않는다(N6).
import 'dart:ui' as ui;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderParagraph, RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';

const _red = Color(0xFFFF0000);
const _shotKey = ValueKey('shot');

/// 차트 + 바로 아래 꽉 찬 빨간 상자(뒤 내용). 글자 크기 [scale].
Widget _host(Widget chart, {double width = 360, double scale = 3.12}) =>
    RepaintBoundary(
      key: _shotKey,
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: true,
            ),
            child: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      chart,
                      Container(
                        key: const ValueKey('after'),
                        height: 900,
                        color: _red,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

void _viewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(500, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// [at] 의 화면 색.
Future<Color> _pixel(WidgetTester tester, Offset at) async {
  final boundary =
      tester.renderObject(find.byKey(_shotKey)) as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final w = image.width;
    image.dispose();
    return (data!, w);
  });
  final (data, w) = bytes!;
  final i = (at.dy.round() * w + at.dx.round()) * 4;
  return Color.fromARGB(
    data.getUint8(i + 3),
    data.getUint8(i),
    data.getUint8(i + 1),
    data.getUint8(i + 2),
  );
}

final _tip = find.byKey(const ValueKey('chart-tooltip'));

/// 툴팁이 뒤 상자까지 내려왔고, 겹친 자리에서 툴팁 면이 위에 그려졌는지.
Future<void> _expectTipOnTop(WidgetTester tester) async {
  expect(_tip, findsOneWidget);
  final tip = tester.getRect(_tip);
  final after = tester.getRect(find.byKey(const ValueKey('after')));
  expect(
    tip.bottom,
    greaterThan(after.top + 24),
    reason: '큰 글자 툴팁은 차트 상자보다 길다(겹치는 자리가 있어야 시험이 뜻이 있다)',
  );
  // 툴팁 아래쪽 안쪽 여백(위아래 10) — 글이 없는 떠 있는 면
  final probe = Offset(tip.center.dx, tip.bottom - 4);
  final color = await _pixel(tester, probe);
  expect(color, isNot(_red), reason: '차트 뒤 내용이 툴팁 위에 그려졌다 — $probe');
}

PChartSeries _series(String key, String label, PChartColor color, double v) =>
    PChartSeries(key: key, label: label, color: color, values: [v, v / 2, v]);

Widget _line() => PLineChart(
  label: 'Trends',
  categories: const ['1', '2', '3'],
  height: 160,
  headFormatter: (c) => 'Dec $c',
  valueFormatter: (v) => '₩${_comma(v.round())}',
  series: [
    _series('income', 'Income', PChartColor.blue, 0),
    _series('expense', 'Expense', PChartColor.red, 1007553945),
  ],
);

String _comma(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

/// 글의 줄 수 — 글자 상자의 윗변이 바뀌는 횟수.
int _lines(WidgetTester tester, Finder text) {
  final p = tester.renderObject<RenderParagraph>(
    find.descendant(of: text, matching: find.byType(RichText)),
  );
  final len = p.text.toPlainText().length;
  final boxes = p.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: len),
  );
  final tops = <double>[];
  for (final b in boxes) {
    if (b.right - b.left < 0.5) continue;
    if (tops.every((t) => (t - b.top).abs() > p.preferredLineHeight / 2)) {
      tops.add(b.top);
    }
  }
  return tops.length;
}

void main() {
  testWidgets('도넛 — 툴팁이 차트보다 길어도 뒤 내용 위에 그려진다', (tester) async {
    _viewport(tester);
    await tester.pumpWidget(
      _host(
        const PDonutChart(
          label: 'Category',
          diameter: 120,
          slices: [
            PDonutSlice(
              key: 'a',
              label: '부모님 생신 선물과 명절에 드리는 용돈',
              amount: 123456789,
              color: PChartColor.orange,
            ),
            PDonutSlice(
              key: 'b',
              label: '식비',
              amount: 100,
              color: PChartColor.blue,
            ),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final pie = tester.getRect(find.byType(PieChart));
    // 큰 조각 — 고리 위(가운데 구멍은 조각이 아니다)
    await tester.tapAt(pie.center + Offset(pie.width * 0.42, 0));
    await tester.pump();
    await _expectTipOnTop(tester);
  });

  testWidgets('선 차트 — 툴팁이 차트보다 길어도 뒤 내용 위에 그려진다', (tester) async {
    _viewport(tester);
    await tester.pumpWidget(_host(_line()));
    await tester.pump(const Duration(seconds: 1));
    final chart = tester.getRect(find.byType(LineChart));
    await tester.tapAt(chart.center);
    await tester.pump();
    await _expectTipOnTop(tester);
  });

  testWidgets('막대 차트 — 툴팁이 차트보다 길어도 뒤 내용 위에 그려진다', (tester) async {
    _viewport(tester);
    await tester.pumpWidget(
      _host(
        PBarChart(
          label: 'Net',
          categories: const ['1', '2', '3'],
          height: 160,
          headFormatter: (c) => 'Dec $c',
          valueFormatter: (v) => '₩${_comma(v.round())}',
          series: [_series('net', 'Net savings', PChartColor.blue, 949211000)],
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final chart = tester.getRect(find.byType(BarChart));
    await tester.tapAt(Offset(chart.left + 60, chart.center.dy));
    await tester.pump();
    await _expectTipOnTop(tester);
  });

  // 같은 부품(PBarChart · PLineChart)을 쓰는 화면의 꼴 — 고정 · 변동(쌓은 막대), 예산(덧줄 · 기준선 · 막대 색),
  // 기간 비교(옅은 비교 계열), 계좌 상세(늘 찍는 점)
  final shapes = <String, Widget Function()>{
    '고정 · 변동(쌓은 막대)': () => PBarChart(
      label: 'Fixed',
      categories: const ['Oct', 'Nov', 'Dec'],
      height: 200,
      stacked: true,
      valueFormatter: (v) => '₩${_comma(v.round())}',
      series: [
        _series('fixed', 'Fixed expenses', PChartColor.blue, 949211000),
        _series('variable', 'Variable expenses', PChartColor.orange, 3000),
      ],
    ),
    '예산(덧줄 · 기준선)': () => PBarChart(
      label: 'Budget',
      categories: const ['Oct', 'Nov', 'Dec'],
      height: 180,
      showValueAxis: false,
      referenceLines: const [100],
      barColor: (i, c) => c.chartBlue,
      valueFormatter: (v) => '${v.round()}%',
      tooltipFooter: (i) => [
        (name: 'Expense', value: '₩1,007,553,945'),
        (name: 'Budget limit', value: '₩900,000,000'),
      ],
      series: [_series('percent', 'Vs. limit', PChartColor.blue, 112)],
    ),
    '기간 비교(옅은 계열)': () => PBarChart(
      label: 'Compare',
      categories: const ['Mon', 'Tue', 'Wed'],
      height: 180,
      valueFormatter: (v) => '₩${_comma(v.round())}',
      series: [
        _series('now', 'This month', PChartColor.blue, 949211000),
        PChartSeries(
          key: 'prev',
          label: 'Last month',
          color: PChartColor.blue,
          weak: true,
          values: const [1000, 2000, 3000],
        ),
      ],
    ),
    '계좌 상세(늘 찍는 점)': () => PLineChart(
      label: 'Balance',
      categories: const ['Oct', 'Nov', 'Dec'],
      height: 160,
      dots: true,
      valueFormatter: (v) => '₩${_comma(v.round())}',
      series: [_series('bal', 'Balance', PChartColor.blue, 949211000)],
    ),
  };
  for (final MapEntry(key: name, value: build) in shapes.entries) {
    testWidgets('$name — 툴팁이 차트보다 길어도 뒤 내용 위에 그려진다', (tester) async {
      _viewport(tester);
      await tester.pumpWidget(_host(build()));
      await tester.pump(const Duration(seconds: 1));
      final chart = tester.getRect(
        find.byWidgetPredicate((w) => w is BarChart || w is LineChart),
      );
      await tester.tapAt(chart.center);
      await tester.pump();
      await _expectTipOnTop(tester);
    });
  }

  testWidgets('글자 2.0 — 홈 도넛도 뒤 내용 위에(안드로이드 최대 글자)', (tester) async {
    _viewport(tester);
    await tester.pumpWidget(
      _host(
        const PDonutChart(
          label: 'Category',
          diameter: 120,
          slices: [
            PDonutSlice(
              key: 'a',
              label: "Gifts and allowances for my parents' birthdays",
              amount: 123545439,
              color: PChartColor.orange,
            ),
            PDonutSlice(
              key: 'b',
              label: 'Food',
              amount: 100,
              color: PChartColor.blue,
            ),
          ],
        ),
        scale: 2,
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final pie = tester.getRect(find.byType(PieChart));
    await tester.tapAt(pie.center + Offset(pie.width * 0.42, 0));
    await tester.pump();
    await _expectTipOnTop(tester);
  });

  testWidgets('글자 3.12 — 이름 낱말 "Expense" 는 꺾이지 않고 금액이 다음 줄로 내려간다', (
    tester,
  ) async {
    _viewport(tester);
    await tester.pumpWidget(_host(_line()));
    await tester.pump(const Duration(seconds: 1));
    final chart = tester.getRect(find.byType(LineChart));
    await tester.tapAt(chart.center);
    await tester.pump();
    final labels = find.byKey(const ValueKey('chart-tooltip-label'));
    final expense = labels.at(1);
    expect(
      find.descendant(of: expense, matching: find.byType(RichText)),
      findsOneWidget,
    );
    expect(_lines(tester, expense), 1, reason: '"Expens / e" 로 꺾이면 안 된다');
    final value = find.byKey(const ValueKey('chart-tooltip-value')).at(1);
    expect(
      tester.getRect(value).top,
      greaterThanOrEqualTo(tester.getRect(expense).bottom - 0.5),
      reason: '금액은 이름 아래 줄',
    );
  });
}
