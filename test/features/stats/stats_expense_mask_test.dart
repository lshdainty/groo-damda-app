// 통계 — 설정 > 금액 가리기 > "지출 거래"(kind.expense)를 켜면 통계의 지출 금액도 가린다(홈 #810 · #816 과 같은 규칙: 화면 카드 +
// 그 금액의 종류). 지출만 다루는 카테고리 · 비교 탭은 원 금액이 하나도 남지 않고, 수입이 섞인 추이 · 고정 탭은 지출 쪽 금액 ·
// 수입−지출(순저축) · 두 계열을 함께 그리는 차트 눈금과 값이 가려진다. 낭독 글(의미 나무)에도 금액이 없어야 한다. 막대 길이 ·
// 퍼센트는 금액이 아니라 그대로. 수입 거래(kind.income)만 가리면 지출 금액은 그대로다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/stats/application/stats_providers.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_model.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_parts.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_screen.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_trend_parts.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';

import '../../support/plain_text.dart';
import '../../support/semantics.dart';
import '../../support/stats_fixtures.dart' as fx;

const _mask = '••••';

const _tabLabel = {
  StatsTab.trend: '추이',
  StatsTab.compare: '비교',
  StatsTab.fixed: '고정 · 변동',
};

/// 이번 기간 합계(시험이 기대 금액을 셈한다).
RangeSummary? _current;

Future<void> _pump(
  WidgetTester tester, {
  Set<String> hidden = const {},
  StatsTab tab = StatsTab.category,
}) async {
  tester.view.physicalSize = const Size(360, 8000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        hideCardProvider.overrideWith((ref, card) => hidden.contains(card)),
        categoriesProvider.overrideWith((ref) async => fx.cats),
        rangeSummaryProvider.overrideWith((ref, r) async {
          final s = fx.summary(fx.Scenario.worst, r.startDate, r.endDate);
          if (fx.isCurrent(r.startDate)) _current = s;
          return s;
        }),
        rangeExpensesProvider.overrideWith(
          (ref, k) async =>
              fx.expenses(fx.Scenario.worst, k.startDate, k.endDate),
        ),
        merchantSummaryProvider.overrideWith(
          (ref, r) async => fx.merchants(fx.Scenario.worst),
        ),
        heatmapProvider.overrideWith(
          (ref, r) async => fx.heat(fx.Scenario.worst),
        ),
        monthlyTrendProvider.overrideWith(
          (ref, m) async => fx.trend(fx.Scenario.worst),
        ),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: const StatsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (tab != StatsTab.category) {
    final f = findText(_tabLabel[tab]!).first;
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }
}

/// 의미 나무의 읽는 글 전부(label · value · hint · tooltip) + 화면의 글.
List<String> _texts(WidgetTester tester) {
  final out = <String>[];
  void walk(SemanticsNode n) {
    final d = n.getSemanticsData();
    out.addAll([
      d.label,
      d.value,
      d.hint,
      d.tooltip,
      d.increasedValue,
      d.decreasedValue,
    ]);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  for (final e in find.byType(Text).evaluate()) {
    final w = e.widget as Text;
    out.add(w.data ?? w.textSpan?.toPlainText() ?? '');
  }
  for (final e in find.byType(RichText).evaluate()) {
    out.add((e.widget as RichText).text.toPlainText());
  }
  return [
    for (final t in out)
      if (t.isNotEmpty)
        plainOf(t.replaceAll('\u2068', '').replaceAll('\u2069', '')),
  ];
}

/// 원 금액(숫자 바로 뒤 "원") — 건수 · 퍼센트는 금액이 아니다.
final _won = RegExp(r'\d원');

String _w(int n) => statsWon(n, false);

/// 보이는 데카르트 차트 · 도넛이 모두 눈금 · 값을 가리는가.
void _expectChartsMasked(WidgetTester tester, {Finder? only}) {
  final carts = tester
      .widgetList<PCartesianChart>(only ?? find.bySubtype<PCartesianChart>())
      .toList();
  for (final ch in carts) {
    expect(ch.valueFormatter?.call(1234567), _mask, reason: ch.label);
    expect(ch.axisFormatter?.call(1234567), _mask, reason: ch.label);
  }
  for (final d in tester.widgetList<PDonutChart>(find.byType(PDonutChart))) {
    expect(d.valueFormatter?.call(1234567), _mask);
  }
}

void main() {
  group('지출 거래를 가리면', () {
    for (final tab in const [StatsTab.category, StatsTab.compare]) {
      testWidgets('${tab.name} 탭 — 화면 · 낭독 글에 원 금액이 하나도 없고 차트 눈금 · 값도 점', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, hidden: {'kind.expense'}, tab: tab);
        final leaked = _texts(tester).where(_won.hasMatch).toList();
        expect(leaked, isEmpty);
        expect(_texts(tester).any((t) => t.contains(_mask)), isTrue);
        _expectChartsMasked(tester);
        handle.dispose();
      });
    }

    testWidgets('추이 탭 — 지출 · 순저축은 가리고, 수입 금액 · 수입 축은 수입 카드를 따른다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, hidden: {'kind.expense'}, tab: StatsTab.trend);

      // 수입 · 지출 추이 — 범례 합계 · 표의 지출 열은 점, 수입은 그대로. 눈금 · 툴팁 값도 계열마다(이중 축 —
      // stats_trend_axis_mask_test 가 그린 글까지 본다)
      final tiles = tester.widget<PChartLegendTiles>(
        find.byType(PChartLegendTiles).first,
      );
      final byKey = {for (final i in tiles.items) i.key: i.total};
      expect(byKey['expense'], _mask);
      expect(byKey['income'], isNot(_mask));
      final table = tester.widget<PChartDataTable>(
        find.byType(PChartDataTable).first,
      );
      for (final row in table.rows) {
        expect(row[2], _mask, reason: row.first);
        expect(row[1], isNot(_mask), reason: row.first);
      }
      // 추이 선 — 오른쪽(지출) 축 · 지출 값만 점, 왼쪽(수입) 축 · 수입 값은 금액
      final line = tester.widget<PLineChart>(find.byType(PLineChart));
      final bySeries = {for (final s in line.series) s.key: s};
      expect(line.rightAxisFormatter?.call(1234567), _mask);
      expect(bySeries['expense']!.valueFormatter?.call(1234567), _mask);
      expect(line.axisFormatter, isNull);
      expect(bySeries['income']!.valueFormatter, isNull);
      // 순저축 · 카테고리 추이 — 눈금 · 값이 점
      _expectChartsMasked(
        tester,
        only: find.byWidgetPredicate((w) => w is PBarChart),
      );
      // 저축률 — 수입은 그대로, 지출 · 저축 금액은 점. 비율도 가린다(줄 이름에 % 없음 — groo-design #352,
      // stats_savings_rate_mask_test 가 고리 · 문장 · 막대까지 본다)
      final legend = tester
          .widgetList<StatsSavingsLegendRow>(find.byType(StatsSavingsLegendRow))
          .toList();
      expect(legend.map((r) => r.amount == _mask), [false, true, true]);
      expect(legend[1].name, isNot(contains('%')));
      handle.dispose();
    });

    testWidgets('고정 · 변동 탭 — 지출 합계 · 고정 · 변동 금액이 화면 · 낭독 글에 없고, 수입은 그대로', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, hidden: {'kind.expense'}, tab: StatsTab.fixed);
      final s = _current!;
      final texts = _texts(tester);
      for (final n in [
        s.totalExpense,
        s.fixedExpense,
        s.totalExpense - s.fixedExpense,
      ]) {
        expect(texts.where((t) => t.contains(_w(n))), isEmpty, reason: _w(n));
      }
      expect(texts.any((t) => t.contains(_w(s.totalIncome))), isTrue);
      // 월별 고정 · 변동(기본 지출) 차트 · 표도 점
      _expectChartsMasked(tester);
      final table = tester.widget<PChartDataTable>(
        find.byType(PChartDataTable).first,
      );
      for (final row in table.rows) {
        expect(row.skip(1), everyElement(_mask), reason: row.first);
      }
      handle.dispose();
    });
  });

  group('수입 거래만 가리면 지출 금액은 그대로', () {
    for (final tab in const [StatsTab.category, StatsTab.compare]) {
      testWidgets('${tab.name} 탭 — 점이 없다', (tester) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, hidden: {'kind.income'}, tab: tab);
        final texts = _texts(tester);
        expect(texts.where((t) => t.contains(_mask)), isEmpty);
        expect(texts.any(_won.hasMatch), isTrue);
        handle.dispose();
      });
    }

    testWidgets('추이 탭 — 지출 범례 · 표 열은 그대로', (tester) async {
      await _pump(tester, hidden: {'kind.income'}, tab: StatsTab.trend);
      final tiles = tester.widget<PChartLegendTiles>(
        find.byType(PChartLegendTiles).first,
      );
      final byKey = {for (final i in tiles.items) i.key: i.total};
      expect(byKey['expense'], isNot(_mask));
      final table = tester.widget<PChartDataTable>(
        find.byType(PChartDataTable).first,
      );
      for (final row in table.rows) {
        expect(row[2], isNot(_mask), reason: row.first);
      }
    });

    testWidgets('고정 · 변동 탭 — 지출 합계는 그대로', (tester) async {
      await _pump(tester, hidden: {'kind.income'}, tab: StatsTab.fixed);
      final texts = _texts(tester);
      expect(texts.any((t) => t.contains(_w(_current!.totalExpense))), isTrue);
    });
  });

  // 도넛 · 열지도(카테고리), 요일 비교(비교), 수입 · 지출 / 순저축(추이), 월별 고정 · 변동(고정). 카테고리 월별 추이는 여러 달
  // 기간에만 있어 구역만 따로 띄운다.
  group('숨은 표 — 보조 기술이 받는 의미 트리', () {
    for (final (tab, count) in const [
      (StatsTab.category, 2),
      (StatsTab.compare, 1),
      (StatsTab.trend, 2),
      (StatsTab.fixed, 1),
    ]) {
      testWidgets('${tab.name} 탭 — 표 $count개가 모두 원 금액으로 읽힌다', (tester) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, tab: tab);
        for (final t in expectChartTablesSpoken(tester, count: count)) {
          expect(plainOf(t), matches(_won));
        }
        handle.dispose();
      });

      testWidgets('${tab.name} 탭 — 가리면 표에서 금액이 한 줄도 읽히지 않는다', (tester) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, hidden: {'kind.expense', 'kind.income'}, tab: tab);
        for (final t in expectChartTablesSpoken(tester, count: count)) {
          expect(t, contains(_mask));
          expect(plainOf(t), isNot(matches(_won)));
        }
        expect(_texts(tester).where(_won.hasMatch), isEmpty);
        handle.dispose();
      });
    }

    testWidgets('category 탭 — 표는 도넛 범례 · 열지도 범례 다음에 읽힌다', (tester) async {
      await _pump(tester);
      final tables = find.byType(PChartDataTable);
      for (final (i, legend) in [
        find.byType(PChartDonutLegend),
        find.byType(StatsHeatLegend),
      ].indexed) {
        expect(
          tester.getRect(tables.at(i)).top,
          greaterThanOrEqualTo(tester.getRect(legend).bottom),
        );
      }
    });

    for (final masked in const [false, true]) {
      testWidgets('카테고리 월별 추이 — ${masked ? '가리면 점' : '원 금액'}으로 읽힌다', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          MaterialApp(
            theme: GrooTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('ko'),
            home: Scaffold(
              body: SingleChildScrollView(
                child: StatsCatTrendSection(
                  period: StatsPeriod(
                    seg: StatsSeg.quarter,
                    from: DateTime(2026, 7),
                    to: DateTime(2026, 9, 30),
                  ),
                  categories: const [],
                  masked: masked,
                  summary: RangeSummary(
                    startDate: '2026-07-01',
                    endDate: '2026-09-30',
                    categoryBreakdown: const [
                      CategoryBreakdown(
                        categoryRowId: 1,
                        categoryName: '식비',
                        expenseType: 'EXPENSE',
                        totalAmount: 960000,
                      ),
                    ],
                    monthlyBuckets: [
                      for (var m = 7; m <= 9; m++)
                        RangeMonthlyBucket(
                          year: 2026,
                          month: m,
                          categoryExpenses: [
                            CategoryAmount(categoryRowId: 1, amount: m * 40000),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final spoken = plainOf(
          expectChartTablesSpoken(tester, count: 1).single,
        );
        expect(spoken.contains('식비 360,000원'), !masked);
        expect(spoken.contains(_mask), masked);
        if (masked) expect(_texts(tester).where(_won.hasMatch), isEmpty);
        handle.dispose();
      });
    }
  });
}
