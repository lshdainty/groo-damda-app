// 열지도 시간대 라벨 열 — 최소 56, 그 언어의 가장 긴 라벨(이름 13 · 700 · 시간 11)이 더 넓으면 그 폭(chart.md 히트맵 라벨 열, A 안).
// 결함 — 영어에서 라벨 열이 56 고정이라 "Afternoon" · "10 AM–2 PM" 이 말줄임("Aftern…" · "10 AM–2 …")으로 잘렸다.
// 폭은 언어마다 숫자를 두지 않고 그 언어의 글을 재서 정한다. 라벨은 글자 크기 설정을 따르지 않으므로 200% 에서도 폭이 같다.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_model.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';

import '../../support/real_fonts.dart';

Widget _host(String lang, Widget child, {double scale = 1}) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: Locale(lang),
  builder: (context, c) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: c!,
  ),
  home: Scaffold(
    body: SingleChildScrollView(
      child: Align(
        alignment: Alignment.topLeft,
        // 폰 375 − 좌우 여백 24 × 2
        child: SizedBox(width: 327, child: child),
      ),
    ),
  ),
);

/// 통계 화면과 같은 여섯 시간대 — 이름 · 시간 글은 그 언어의 실제 글.
List<PHeatmapRow> _statsRows(String lang) {
  final l = lookupAppLocalizations(Locale(lang));
  return [
    for (var r = 0; r < heatRowHours.length; r++)
      PHeatmapRow(key: 'row$r', label: heatRowLabel(l, r), sub: heatSub(r)),
  ];
}

PHeatmap _heat(List<PHeatmapRow> rows) => PHeatmap(
  label: '열지도',
  rows: rows,
  columns: [
    for (final d in ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'])
      PHeatmapColumn(key: d, label: d),
  ],
  values: [
    for (var r = 0; r < rows.length; r++)
      [for (var c = 0; c < 7; c++) (r + c + 1) * 1000.0],
  ],
);

/// 라벨 열 폭 — 첫 칸 왼쪽에서 열지도 왼쪽 · 칸 사이 6 을 뺀 값.
double _labelColumn(WidgetTester tester) =>
    tester.getTopLeft(find.byKey(const ValueKey('chart-heatmap-cell-0-0'))).dx -
    tester.getTopLeft(find.byKey(const ValueKey('chart-heatmap'))).dx -
    kHeatGap;

/// 라벨 글(이름 · 시간)마다 그려진 글 그대로의 한 줄 폭.
List<(String, RenderParagraph, double)> _labels(WidgetTester tester, int rows) {
  final out = <(String, RenderParagraph, double)>[];
  for (var r = 0; r < rows; r++) {
    for (final key in ['chart-heatmap-row-$r', 'chart-heatmap-row-sub-$r']) {
      final rp = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(RichText),
        ),
      );
      final painter = TextPainter(
        text: rp.text,
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
      )..layout();
      out.add((rp.text.toPlainText(), rp, painter.width));
      painter.dispose();
    }
  }
  return out;
}

/// 줄을 바꾸지 않고 · 낱말을 끊지 않고 · 말줄임 없이 다 보인다.
void _expectWhole(WidgetTester tester, int rows) {
  for (final (text, rp, natural) in _labels(tester, rows)) {
    expect(rp.didExceedMaxLines, isFalse, reason: '"$text" 가 잘렸다');
    expect(rp.overflow, isNot(TextOverflow.ellipsis), reason: '"$text" 말줄임');
    expect(
      rp.size.width,
      greaterThanOrEqualTo(natural - 0.01),
      reason: '"$text" 한 줄 폭 $natural 이 칸 ${rp.size.width} 를 넘는다',
    );
    final line = rp.text.style!.fontSize! * rp.text.style!.height!;
    expect(
      rp.size.height,
      lessThanOrEqualTo(line + 0.01),
      reason: '"$text" 두 줄',
    );
  }
}

void main() {
  setUpAll(loadRealFonts);
  tearDown(() => Intl.defaultLocale = null);

  testWidgets('en — 라벨 열은 가장 긴 라벨 폭(56 보다 넓다), 줄바꿈 · 말줄임 없음', (tester) async {
    Intl.defaultLocale = 'en';
    final rows = _statsRows('en');
    expect(rows[1].sub, '10 AM–2 PM');
    await tester.pumpWidget(_host('en', _heat(rows)));
    final widest = _labels(
      tester,
      rows.length,
    ).map((e) => e.$3.ceilToDouble()).reduce(math.max);
    expect(widest, greaterThan(kHeatLabelColumn));
    expect(_labelColumn(tester), moreOrLessEquals(widest));
    _expectWhole(tester, rows.length);
  });

  testWidgets('ko — 라벨 열은 56 그대로', (tester) async {
    Intl.defaultLocale = 'ko';
    final rows = _statsRows('ko');
    await tester.pumpWidget(_host('ko', _heat(rows)));
    expect(_labelColumn(tester), kHeatLabelColumn);
    _expectWhole(tester, rows.length);
  });

  testWidgets('폭은 언어마다 숫자가 아니라 글을 재서 정한다 — 더 긴 라벨이면 그 폭', (tester) async {
    Intl.defaultLocale = 'en';
    final rows = [
      ..._statsRows('en'),
      const PHeatmapRow(key: 'long', label: 'Late night and dawn', sub: '1–2'),
    ];
    await tester.pumpWidget(_host('en', _heat(rows)));
    final widest = _labels(
      tester,
      rows.length,
    ).map((e) => e.$3.ceilToDouble()).reduce(math.max);
    expect(_labels(tester, rows.length).last.$1, '1–2');
    expect(widest, greaterThan(70));
    expect(_labelColumn(tester), moreOrLessEquals(widest));
    _expectWhole(tester, rows.length);
  });

  testWidgets('글자 200% 에서도 라벨 열 폭은 100% 와 같다(고정 크기로 잰다)', (tester) async {
    Intl.defaultLocale = 'en';
    final rows = _statsRows('en');
    await tester.pumpWidget(_host('en', _heat(rows)));
    final at100 = _labelColumn(tester);
    await tester.pumpWidget(_host('en', _heat(rows), scale: 2));
    await tester.pump();
    expect(_labelColumn(tester), at100);
    _expectWhole(tester, rows.length);
  });
}
