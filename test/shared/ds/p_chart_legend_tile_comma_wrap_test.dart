// 지표 타일 합계 — 큰 글자에서도 금액은 쉼표 **뒤**에서만 줄을 바꾼다(DESIGN.md "줄바꿈" · 툴팁 #821 과 같은 규칙). en AX5 통계 추이에서
// "₩234," 묶음이 반 폭 타일보다 넓어 쉼표 앞에서 꺾였다("₩234" / ",567,")(QA iOS a78a31f0 — 사용자 승인 16번). 묶음이 들어가지
// 않으면 타일이 줄을 바꾼다(chart.yaml legendTile gap — "넘치면 줄바꿈").
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';

Widget _host(double scale, {double width = 343}) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('en'),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: Scaffold(
        body: SingleChildScrollView(
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: const PChartLegendTiles(
                items: [
                  PChartLegendItem(
                    key: 'income',
                    label: 'Income',
                    color: PChartColor.blue,
                    total: '₩234,567,890',
                  ),
                  PChartLegendItem(
                    key: 'expense',
                    label: 'Expense',
                    color: PChartColor.red,
                    total: '₩1,215,465,312',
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

RenderParagraph _paragraph(WidgetTester tester, Finder text) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: text, matching: find.byType(RichText)),
    );

/// 보이는 글자 [i] 의 윗변.
double _top(RenderParagraph p, int i) => p
    .getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + 1))
    .first
    .top;

/// 쉼표가 모두 앞 숫자와 같은 줄에 있는지 — 쉼표가 새 줄 맨 앞에 오면 실패.
void _expectCommaAfter(WidgetTester tester, String key) {
  final total = find.descendant(
    of: find.byKey(ValueKey('chart-legend-tile-$key')),
    matching: find.byKey(const ValueKey('chart-legend-total')),
  );
  final p = _paragraph(tester, total);
  final text = p.text.toPlainText();
  var commas = 0;
  for (var i = 0; i < text.length; i++) {
    if (text[i] != ',') continue;
    commas++;
    // 앞의 보이는 숫자(줄바꿈 막는 글자 U+2060 을 건너뜀)
    var j = i - 1;
    while (j >= 0 && text.codeUnitAt(j) == 0x2060) {
      j--;
    }
    expect(
      _top(p, i),
      closeTo(_top(p, j), 0.5),
      reason: '$key: 쉼표가 앞 숫자 "${text[j]}" 와 다른 줄 — 쉼표 앞에서 꺾였다',
    );
  }
  expect(commas, greaterThan(1));
}

Rect _tile(WidgetTester tester, String key) =>
    tester.getRect(find.byKey(ValueKey('chart-legend-tile-$key')));

void main() {
  testWidgets('글자 3.1 — 쉼표 앞에서 꺾이지 않는다(묶음이 안 들어가면 타일이 줄을 바꾼다)', (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(3.1));
    _expectCommaAfter(tester, 'income');
    _expectCommaAfter(tester, 'expense');
    expect(
      _tile(tester, 'expense').top,
      greaterThan(_tile(tester, 'income').bottom),
      reason: '타일이 줄을 바꿨다',
    );
  });

  testWidgets('보통 글자 — 두 타일이 한 줄(전과 같다)', (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(1));
    final a = _tile(tester, 'income');
    final b = _tile(tester, 'expense');
    expect(b.top, a.top);
    expect(a.width, closeTo((343 - 8) / 2, 0.5));
  });
}
