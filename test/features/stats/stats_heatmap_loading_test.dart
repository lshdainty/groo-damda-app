// 통계 열지도의 기다리는 모습 — 시간대 라벨(이름 · 시간) · 요일 머리는 서버 값이 아닌 고정 글이라 기다리는 동안에도 그대로 그리고,
// 7 × 6 칸만 스켈레톤으로 둔다("스켈레톤은 서버 데이터 자리에만"). 결함 — 열지도 자리 전체를 회색 면 하나로 그려 라벨 · 요일이 없었고,
// 값이 오면 영어 라벨 열(가장 긴 라벨 폭)이 그제야 생겨 칸이 밀렸다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_model.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_parts.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';

import '../../support/real_fonts.dart';

Widget _host(String lang, List<HeatmapCell>? cells) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: Locale(lang),
  home: Scaffold(
    body: SingleChildScrollView(
      child: SizedBox(
        // 폰 375 − 좌우 여백 24 × 2
        width: 327,
        child: StatsHeatmapSection(
          period: StatsPeriod(
            seg: StatsSeg.month,
            from: DateTime(2026, 12),
            to: DateTime(2026, 12, 31),
          ),
          cells: cells,
          masked: false,
        ),
      ),
    ),
  ),
);

const _cells = [
  HeatmapCell(dayOfWeek: 1, hour: 6, totalAmount: 12000),
  HeatmapCell(dayOfWeek: 3, hour: 14, totalAmount: 32000),
  HeatmapCell(dayOfWeek: 6, hour: 18, totalAmount: 66000),
];

/// 라벨 열 폭 — 첫 칸 왼쪽에서 열지도 왼쪽 · 칸 사이 6 을 뺀 값.
double _labelColumn(WidgetTester tester) =>
    tester.getTopLeft(find.byKey(const ValueKey('chart-heatmap-cell-0-0'))).dx -
    tester.getTopLeft(find.byKey(const ValueKey('chart-heatmap'))).dx -
    kHeatGap;

/// 보이는 라벨 · 요일 머리 글.
List<String> _texts(WidgetTester tester) => [
  for (var r = 0; r < 6; r++) ...[
    tester.widget<Text>(find.byKey(ValueKey('chart-heatmap-row-$r'))).data!,
    tester.widget<Text>(find.byKey(ValueKey('chart-heatmap-row-sub-$r'))).data!,
  ],
  for (var c = 0; c < 7; c++)
    tester.widget<Text>(find.byKey(ValueKey('chart-heatmap-column-$c'))).data!,
];

void main() {
  setUpAll(loadRealFonts);
  tearDown(() => Intl.defaultLocale = null);

  for (final lang in ['en', 'ko']) {
    testWidgets('$lang — 기다리는 동안 라벨 · 요일 글이 보이고 칸만 스켈레톤, 라벨 열 폭은 값이 온 뒤와 같다', (
      tester,
    ) async {
      Intl.defaultLocale = lang;
      await tester.pumpWidget(_host(lang, null));
      // 기다리는 영역은 1초부터 보인다
      await tester.pump(const Duration(milliseconds: 1100));
      // 기다리는 영역(시간표 · 상태 글 낭독, skeleton.md "알리기") 안이고, 열지도 자체는 보조 기술에 숨긴다(회색 면 · 고정 글뿐)
      final heat = find.byKey(const ValueKey('chart-heatmap'));
      expect(
        find.ancestor(of: heat, matching: find.byType(PLoadingRegion)),
        findsOneWidget,
      );
      expect(
        find.ancestor(
          of: heat,
          matching: find.byWidgetPredicate(
            (w) => w is ExcludeSemantics && w.excluding,
          ),
        ),
        findsWidgets,
      );
      final loadingTexts = _texts(tester);
      final loadingCol = _labelColumn(tester);
      // 칸 마흔둘 — 값 칸이 아니라 스켈레톤
      for (var r = 0; r < 6; r++) {
        for (var c = 0; c < 7; c++) {
          expect(
            find.descendant(
              of: find.byKey(ValueKey('chart-heatmap-cell-$r-$c')),
              matching: find.byType(GestureDetector),
            ),
            findsNothing,
            reason: '기다리는 칸 $r-$c 는 누를 수 없는 스켈레톤',
          );
        }
      }

      await tester.pumpWidget(_host(lang, _cells));
      await tester.pump();
      expect(loadingTexts, _texts(tester));
      expect(
        find.ancestor(
          of: find.byKey(const ValueKey('chart-heatmap')),
          matching: find.byType(PLoadingRegion),
        ),
        findsNothing,
      );
      expect(loadingCol, _labelColumn(tester));
      if (lang == 'en') {
        expect(loadingCol, greaterThan(kHeatLabelColumn));
      } else {
        expect(loadingCol, kHeatLabelColumn);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
