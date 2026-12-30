// 디자인시스템 판정(12-30 9번 · 앱 #820 추가 판정) — 차트 툴팁 줄은 이름이 먼저 낱말 단위로 줄을 바꾸고 금액은 한 줄을 지킨다.
// 금액이 이름 옆 한 줄에 못 서면 먼저 통째로 다음 줄 오른쪽으로 가고(사이 0), 새 줄에서도 넘칠 때만 쉼표 뒤에서 꺾는다
// (DESIGN.md "줄바꿈" 의 "띄어쓰기에서 먼저 넘깁니다" — "이체" / "100,000원", 웹 #863 과 같은 차례).
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required double width,
    required double scale,
    required String name,
    required String value,
  }) async {
    tester.view.physicalSize = const Size(500, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: GrooTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(500, 600),
            textScaler: TextScaler.linear(scale),
          ),
          child: Scaffold(
            body: Center(
              child: RepaintBoundary(
                child: SizedBox(
                  width: width,
                  child: PChartTooltip(
                    head: '12월',
                    rows: [
                      PChartTooltipRow(
                        swatch: Colors.blue,
                        name: name,
                        value: value,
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
  }

  RenderParagraph paragraph(WidgetTester tester, String key) => tester
      .renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(RichText),
          matchRoot: true,
        ),
      )
      .single;

  // 줄마다 시작 자리(글자 상자의 윗변이 바뀌는 자리) — 줄 수와 줄이 바뀐 자리를 본다. 폭 0 글자(이음 · 줄바꿈 자리)는 건너뛴다
  List<int> lineStarts(RenderParagraph p) {
    final text = p.text.toPlainText();
    final starts = <int>[];
    double? top;
    for (var i = 0; i < text.length; i++) {
      final boxes = p.getBoxesForSelection(
        TextSelection(baseOffset: i, extentOffset: i + 1),
      );
      if (boxes.isEmpty || boxes.first.right - boxes.first.left < 0.01) {
        continue;
      }
      // 윗변이 한 줄 높이의 절반 넘게 내려가면 새 줄 — 글꼴마다 다른 상자 높이의 작은 차이는 같은 줄
      final b = boxes.first;
      if (top == null || b.top > top + (b.bottom - b.top) / 2) starts.add(i);
      top = top == null || b.top > top + (b.bottom - b.top) / 2 ? b.top : top;
    }
    return starts;
  }

  testWidgets('큰 글자 — 이름이 먼저 낱말 단위로 줄을 바꾸고 금액은 한 줄', (tester) async {
    await pump(
      tester,
      width: 300,
      scale: 2,
      name: '카페 간식 디저트 모임',
      value: '9,321원',
    );
    expect(tester.takeException(), isNull);
    expect(lineStarts(paragraph(tester, 'chart-tooltip-value')), hasLength(1));
    final name = paragraph(tester, 'chart-tooltip-label');
    final starts = lineStarts(name);
    expect(starts.length, greaterThan(1));
    // 낱말 단위 — 새 줄은 띄어쓰기 뒤에서 시작한다
    final text = name.text.toPlainText();
    for (final s in starts.skip(1)) {
      expect(
        text.substring(0, s).replaceAll(RegExp('[\u2060\u200B]'), ''),
        endsWith(' '),
        reason: '줄은 띄어쓰기에서 바뀐다($s)',
      );
    }
    // 라벨 ↔ 값 12 이상 · 값은 줄 오른쪽 끝(안 여백 12)
    final label = tester.getRect(
      find.byKey(const ValueKey('chart-tooltip-label')),
    );
    final value = tester.getRect(
      find.byKey(const ValueKey('chart-tooltip-value')),
    );
    expect(value.left - label.right, greaterThanOrEqualTo(12 - 0.01));
    final tip = tester.getRect(find.byKey(const ValueKey('chart-tooltip')));
    expect(tip.right - 12 - value.right, closeTo(0, 0.5));
  });

  testWidgets('금액이 이름 옆 한 줄에 못 서면 통째로 다음 줄 오른쪽 — 쉼표에서 꺾지 않는다', (tester) async {
    await pump(tester, width: 340, scale: 2, name: '지출', value: '−1,234,567원');
    expect(tester.takeException(), isNull);
    expect(lineStarts(paragraph(tester, 'chart-tooltip-label')), hasLength(1));
    expect(
      lineStarts(paragraph(tester, 'chart-tooltip-value')),
      hasLength(1),
      reason: '새 줄에서는 한 줄에 든다',
    );
    final label = tester.getRect(
      find.byKey(const ValueKey('chart-tooltip-label')),
    );
    final value = tester.getRect(
      find.byKey(const ValueKey('chart-tooltip-value')),
    );
    // 이름 줄 아래 사이 0 · 줄 오른쪽 끝(안 여백 12)
    expect(value.top, closeTo(label.bottom, 0.5));
    final tip = tester.getRect(find.byKey(const ValueKey('chart-tooltip')));
    expect(tip.right - 12 - value.right, closeTo(0, 0.5));
  });

  testWidgets('새 줄에서도 넘칠 때만 쉼표 뒤에서 꺾는다 — 이름은 앞 줄에 홀로', (tester) async {
    await pump(
      tester,
      width: 260,
      scale: 2,
      name: '지출',
      value: '−123,456,789원',
    );
    expect(tester.takeException(), isNull);
    expect(lineStarts(paragraph(tester, 'chart-tooltip-label')), hasLength(1));
    final label = tester.getRect(
      find.byKey(const ValueKey('chart-tooltip-label')),
    );
    final valueRect = tester.getRect(
      find.byKey(const ValueKey('chart-tooltip-value')),
    );
    expect(valueRect.top, closeTo(label.bottom, 0.5), reason: '금액은 새 줄 맨 앞부터');
    final value = paragraph(tester, 'chart-tooltip-value');
    final text = value.text.toPlainText();
    final starts = lineStarts(value);
    expect(starts.length, greaterThan(1));
    for (final s in starts.skip(1)) {
      expect(
        text.substring(0, s).replaceAll('\u2060', ''),
        endsWith(',\u200B'),
        reason: '쉼표 뒤 줄바꿈 자리에서만($s)',
      );
    }
  });

  testWidgets('보통 글자 — 이름 · 금액 모두 한 줄, 툴팁 폭은 내용만큼', (tester) async {
    await pump(
      tester,
      width: 460,
      scale: 1,
      name: '카페·간식·디저트 모임 지출 항목',
      value: '987,654,321원',
    );
    expect(lineStarts(paragraph(tester, 'chart-tooltip-label')), hasLength(1));
    expect(lineStarts(paragraph(tester, 'chart-tooltip-value')), hasLength(1));
  });
}
