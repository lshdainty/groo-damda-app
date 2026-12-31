// 선 차트의 첫 점 · 끝 점은 그리는 자리의 왼쪽 끝 · 오른쪽 끝에 그대로 걸쳐 선다 — 점의 바깥쪽 절반은 그리는 자리 밖이다.
// 라이브러리는 그리는 자리 안만 짚은 것으로 받아, 끝 점의 가운데와 오른쪽을 누르면 툴팁이 뜨지 않고 떠 있던 것도 닫혔다
// (QA 2027-01-01, 자산 추이 4/4). 값이 0 인 점의 아래쪽 절반도 같다. 그리는 자리 둘레 22(누르는 자리 44 의 절반)까지는 가까운
// 점을 짚은 것으로 본다. 그림은 그대로다.
import 'package:fl_chart/fl_chart.dart';
// ignore: implementation_imports
import 'package:fl_chart/src/chart/line_chart/line_chart_renderer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';

import '../../support/offline_shot.dart';
import '../../support/plain_text.dart';

const _outside = ValueKey('outside');

Widget _host(Widget chart, {double textScale = 1}) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: RepaintBoundary(key: offlineShotKey, child: child),
  ),
  home: Scaffold(
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(key: _outside, height: 120, width: 360),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: chart,
        ),
      ],
    ),
  ),
);

/// 앱에서 선 차트를 쓰는 꼴 전부 — 누르는 자리의 첫 칸 · 끝 칸 머리와 함께.
final Map<String, PLineChart Function()> _shapes = {
  '순자산 추이(점 12)': () => PLineChart(
    label: 'net',
    height: 140,
    area: false,
    dots: true,
    categories: [for (var m = 1; m <= 12; m++) 'M$m'],
    series: const [
      PChartSeries(
        key: 'n',
        label: '순자산',
        color: PChartColor.blue,
        values: [
          0, 0, 0, 0, 0, 0, 0, 0, -9e8, -8e8, -5e8, 1838997, //
        ],
      ),
    ],
  ),
  '통계 누적(축 둘 · 점 없음)': () => PLineChart(
    label: 'trend',
    height: 200,
    categories: [for (var d = 1; d <= 30; d++) 'M$d'],
    series: [
      PChartSeries(
        key: 'e',
        label: '지출',
        color: PChartColor.red,
        values: [for (var d = 1; d <= 30; d++) 10000.0 * d],
      ),
      PChartSeries(
        key: 'i',
        label: '수입',
        color: PChartColor.blue,
        onRight: true,
        values: [for (var d = 1; d <= 30; d++) 300000.0 * d],
      ),
    ],
  ),
};

Future<void> _pumpChart(
  WidgetTester tester,
  Widget chart, {
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(360 * 2, 420 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await loadOfflineShotFonts();
  await tester.pumpWidget(_host(chart, textScale: textScale));
  await tester.pump(const Duration(seconds: 1));
}

Rect _plot(WidgetTester tester) => tester.getRect(find.byType(LineChartLeaf));

Future<void> _tapAt(WidgetTester tester, Offset at) async {
  await tester.tapAt(at);
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  for (final scale in [1.0, 3.12]) {
    for (final e in _shapes.entries) {
      testWidgets('${e.key} · 글자 $scale — 첫 점 · 끝 점의 바깥쪽을 눌러도 그 점을 짚는다', (
        tester,
      ) async {
        await _pumpChart(tester, e.value(), textScale: scale);
        final plot = _plot(tester);
        final first = e.value().categories.first;
        final last = e.value().categories.last;
        final missed = <String>[];
        for (final (name, dx, head) in [
          ('끝 점 가운데', plot.right, last),
          ('끝 점 오른쪽 2', plot.right + 2, last),
          ('끝 점 오른쪽 7', plot.right + 7, last),
          ('첫 점 가운데', plot.left, first),
          ('첫 점 왼쪽 2', plot.left - 2, first),
          ('첫 점 왼쪽 20', plot.left - 20, first),
        ]) {
          // 가운데 점을 먼저 짚어 둔다 — 떠 있던 것이 닫히지 않고 옮겨 간다
          await _tapAt(tester, plot.center);
          expect(find.byType(PChartTooltip), findsOneWidget);
          await _tapAt(tester, Offset(dx, plot.center.dy));
          final tip = find.descendant(
            of: find.byType(PChartTooltip),
            matching: findPlain(head),
          );
          if (tip.evaluate().isEmpty) missed.add(name);
        }
        await _tapAt(tester, plot.center);
        await _tapAt(tester, Offset(plot.right + 2, plot.center.dy));
        await offlineShot(
          tester,
          'line_edge_${_shapes.keys.toList().indexOf(e.key)}_$scale',
        );
        expect(missed, isEmpty, reason: '눌러도 그 점을 짚지 못한 자리');
      });
    }
  }

  testWidgets('값이 0 인 점의 아래쪽 절반을 눌러도 짚는다', (tester) async {
    await _pumpChart(tester, _shapes.values.last());
    final plot = _plot(tester);
    await _tapAt(tester, Offset(plot.center.dx, plot.bottom + 2));
    expect(find.byType(PChartTooltip), findsOneWidget);
  });

  testWidgets('차트 밖을 누르면 전처럼 닫힌다', (tester) async {
    await _pumpChart(tester, _shapes.values.first());
    await _tapAt(tester, _plot(tester).centerRight);
    expect(find.byType(PChartTooltip), findsOneWidget);
    await _tapAt(tester, tester.getCenter(find.byKey(_outside)));
    expect(find.byType(PChartTooltip), findsNothing);
  });

  testWidgets('끝 점 오른쪽에서 눌러 끌면 손가락 자리의 점을 짚는다', (tester) async {
    await _pumpChart(tester, _shapes.values.first());
    final plot = _plot(tester);
    final g = await tester.startGesture(Offset(plot.right + 6, plot.center.dy));
    await tester.pump(const Duration(milliseconds: 600));
    // 여섯째 점(M6) 위
    await g.moveTo(Offset(plot.left + plot.width * 5 / 11, plot.center.dy));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.descendant(
        of: find.byType(PChartTooltip),
        matching: findPlain('M6'),
      ),
      findsOneWidget,
    );
    await g.up();
    await tester.pump(const Duration(milliseconds: 100));
  });
}
