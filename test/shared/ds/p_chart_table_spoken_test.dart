// 숨은 표(PChartDataTable) — 눈에는 자리도 그림도 없고, 보조 기술에는 실제로 읽힌다(chart.md "보조 기술 — 표로 보기").
// 크기 0 인 의미 노드는 Flutter 가 트리에서 빼므로 뿌리에서 걸어 확인한다(getSemantics 는 빠진 노드도 돌려준다).
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';

import '../../support/semantics.dart';

const _table = PChartDataTable(
  caption: '10월 추이',
  columns: [
    PChartDataColumn('날짜'),
    PChartDataColumn('수입'),
    PChartDataColumn('지출'),
  ],
  rows: [
    ['10월 1일', '0원', '18,000원'],
    ['10월 2일', '4,200,000원', '36,000원'],
  ],
);

final _shot = GlobalKey();

Widget _host(Widget child) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: GrooTheme.light(),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: RepaintBoundary(
        key: _shot,
        child: SizedBox(width: 320, child: child),
      ),
    ),
  ),
);

Widget _screen({
  CrossAxisAlignment align = CrossAxisAlignment.stretch,
  bool table = true,
}) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: align,
  children: [
    const SizedBox(width: 320, height: 40, child: Text('위 글')),
    if (table) _table,
    const Text('아래 글'),
  ],
);

Future<Uint8List> _pixels(WidgetTester tester) async =>
    (await tester.runAsync(() async {
      final r =
          _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await r.toImage(pixelRatio: 3);
      return (await img.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
    }))!;

void main() {
  for (final align in CrossAxisAlignment.values) {
    if (align == CrossAxisAlignment.baseline) continue;
    testWidgets('${align.name} — 줄마다 읽히고, 차지하는 높이는 0', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(_screen(align: align)));
      final spoken = expectChartTablesSpoken(tester, count: 1).single;
      expect(
        spoken,
        '10월 1일, 수입 0원, 지출 18,000원\n10월 2일, 수입 4,200,000원, 지출 36,000원',
      );
      expect(tester.getSize(find.byType(PChartDataTable)).height, 0);
      handle.dispose();
    });
  }

  testWidgets('읽는 순서 — 위 글, 표 이름, 줄마다, 아래 글(머리 줄은 없다)', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(_screen()));
    final order = tester.semantics
        .simulatedAccessibilityTraversal()
        .map((n) => n.label)
        .where((l) => l.isNotEmpty)
        .toList();
    expect(order, [
      '위 글',
      '10월 추이',
      '10월 1일, 수입 0원, 지출 18,000원',
      '10월 2일, 수입 4,200,000원, 지출 36,000원',
      '아래 글',
    ]);
    handle.dispose();
  });

  testWidgets('줄이 없으면 표 이름도 읽지 않는다', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        const PChartDataTable(
          caption: '10월 추이',
          columns: [PChartDataColumn('날짜'), PChartDataColumn('수입')],
          rows: [],
        ),
      ),
    );
    expect(spokenNodes(tester).where((n) => n.label.isNotEmpty), isEmpty);
    handle.dispose();
  });

  testWidgets('줄이 31개여도 앞 차트 · 뒤 단추를 덮지 않아 짚어 읽기와 누르기가 그대로다', (tester) async {
    final handle = tester.ensureSemantics();
    var chart = 0, below = 0;
    await tester.pumpWidget(
      _host(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              label: '차트',
              container: true,
              child: GestureDetector(
                onTap: () => chart++,
                child: const ColoredBox(
                  color: Color(0xFFEEEEEE),
                  child: SizedBox(height: 100),
                ),
              ),
            ),
            PChartDataTable(
              caption: '10월 추이',
              columns: const [PChartDataColumn('날짜'), PChartDataColumn('수입')],
              rows: [
                for (var d = 1; d <= 31; d++) ['10월 $d일', '$d원'],
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              label: '범례',
              container: true,
              child: GestureDetector(
                onTap: () => below++,
                child: const ColoredBox(
                  color: Color(0xFFDDDDDD),
                  child: SizedBox(height: 44),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    expectChartTablesSpoken(tester, count: 1);
    final order = tester.semantics.simulatedAccessibilityTraversal().toList();
    final others = [
      for (final n in order)
        if (n.label == '차트' || n.label == '범례') semanticsRect(n),
    ];
    expect(others, hasLength(2));
    for (final n in order.where((n) => n.label.contains('10월'))) {
      for (final o in others) {
        expect(semanticsRect(n).overlaps(o), isFalse, reason: n.label);
      }
    }
    // 차트의 맨 아래 끝 · 범례의 맨 위 끝을 눌러도 그대로 받는다
    await tester.tapAt(const Offset(160, 99.5));
    await tester.tapAt(const Offset(160, 108.5));
    expect((chart, below), (1, 1));
    handle.dispose();
  });

  testWidgets('보이는 모양은 표가 없을 때와 픽셀까지 같다', (tester) async {
    await tester.pumpWidget(_host(_screen()));
    final withTable = await _pixels(tester);
    final size = tester.getSize(find.byKey(_shot));
    await tester.pumpWidget(_host(_screen(table: false)));
    expect(tester.getSize(find.byKey(_shot)), size);
    expect(await _pixels(tester), withTable);
  });
}
