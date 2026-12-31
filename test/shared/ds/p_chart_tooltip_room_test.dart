// 차트 툴팁이 놓이는 자리 — 위 끝은 고정된 머리 · 탭의 아랫변, 아래 끝은 메뉴 막대의 윗변, 띄우는 여백 8(디자인시스템 판정
// 2026-12-31 T1). 툴팁이 떠 있는 메뉴 막대 밑으로 들어가 금액이 가려졌다(QA iOS d3bc5081).
//
//   ① 툴팁이 있는 차트 모두(도넛 · 선 · 막대 · 열지도) × 글자 100 · 200 · 312% × 바 바로 위 · 머리 바로 아래
//   ② 다 안 들어가면 이름을 한 줄("…")로, 금액은 다 보인다. 그래도 안 들어가면 금액 줄이 보이게 아래 끝에
//   ③ 줄어든 바 · 바 없는 화면
//   ④ 색 네모는 이름 첫 줄의 가운데 — 한 줄이면 지금 자리 그대로
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/hide_cards_repository.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset_summary.dart';
import 'package:groo_damda_app/features/budget/application/budget_providers.dart';
import 'package:groo_damda_app/features/budget/domain/budget.dart';
import 'package:groo_damda_app/features/dashboard/application/dashboard_providers.dart';
import 'package:groo_damda_app/features/dashboard/domain/dashboard_summary.dart';
import 'package:groo_damda_app/features/dashboard/presentation/dashboard_screen.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/notification/application/notification_providers.dart';
import 'package:groo_damda_app/features/stats/application/stats_providers.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';
import 'package:groo_damda_app/shared/widgets/mobile_scaffold.dart';

import '../../support/hide_cards_fake.dart';
import '../../support/offline_shot.dart';
import '../../support/real_fonts.dart';

const _long = '아주 긴 이름의 여행 준비물 구입과 부모님 생신 선물과 명절에 드리는 용돈';
double _headHeight = 48;
const _head = ValueKey('fixed-head');

String _comma(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
String _won(double v) => '${_comma(v.round())}원';

PChartSeries _series(String key, String label, PChartColor color, double v) =>
    PChartSeries(key: key, label: label, color: color, values: [v, v, v]);

final _charts = <String, Widget Function()>{
  '도넛': () => const PDonutChart(
    label: '카테고리',
    diameter: 120,
    slices: [
      PDonutSlice(
        key: 'a',
        label: _long,
        amount: 98765432,
        color: PChartColor.orange,
      ),
    ],
  ),
  '선': () => PLineChart(
    label: '추이',
    categories: const ['10월', '11월', '12월'],
    height: 160,
    valueFormatter: _won,
    series: [
      _series('income', '수입', PChartColor.blue, 1007553945),
      _series('expense', '지출', PChartColor.red, 98765432),
    ],
  ),
  '막대': () => PBarChart(
    label: '고정 · 변동',
    categories: const ['10월', '11월', '12월'],
    height: 160,
    stacked: true,
    valueFormatter: _won,
    series: [
      _series('fixed', '고정 지출', PChartColor.blue, 1007553945),
      _series('variable', '고정 제외 지출', PChartColor.green, 98765432),
    ],
  ),
  '열지도': () => PHeatmap(
    label: '요일 · 시간대',
    rows: const [PHeatmapRow(key: 'am', label: '오전', sub: '6~12시')],
    columns: const [
      PHeatmapColumn(key: 'mon', label: '월'),
      PHeatmapColumn(key: 'tue', label: '화'),
      PHeatmapColumn(key: 'wed', label: '수'),
      PHeatmapColumn(key: 'thu', label: '목'),
      PHeatmapColumn(key: 'fri', label: '금'),
    ],
    values: const [
      [98765432, 98765432, 98765432, 98765432, 98765432],
    ],
  ),
};

/// 고정된 머리 아래 스크롤 본문 — 차트를 가운데에 두고 위아래로 넉넉히 비운다.
class _Body extends StatelessWidget {
  const _Body(this.chart);
  final Widget chart;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        key: _head,
        height: _headHeight,
        color: const Color(0xFFEEEEEE),
      ),
      Expanded(
        child: SingleChildScrollView(
          key: const ValueKey('body'),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 1200),
          child: KeyedSubtree(key: const ValueKey('chart'), child: chart),
        ),
      ),
    ],
  );
}

final _nav = find.byKey(const ValueKey('bottom-navigation-bar'));
final _tip = find.byKey(const ValueKey('chart-tooltip'));
final _label = find.byKey(const ValueKey('chart-tooltip-label'));
final _value = find.byKey(const ValueKey('chart-tooltip-value'));
final _swatch = find.byKey(const ValueKey('chart-tooltip-swatch'));

/// 셸(상단 바 + 메뉴 막대) 안 화면. [chart] 가 없으면 진짜 홈이다.
Future<void> _shell(
  WidgetTester tester, {
  Widget? chart,
  double scale = 1,
  Size size = const Size(402, 874),
  EdgeInsets safe = const EdgeInsets.only(top: 59, bottom: 34),
}) async {
  SharedPreferences.setMockInitialValues({'pd-locale': 'ko'});
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.view.padding = FakeViewPadding(
    top: safe.top * 2,
    bottom: safe.bottom * 2,
  );
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  Widget page() => chart == null ? const DashboardScreen() : _Body(chart);
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MobileScaffold(navigationShell: shell),
        branches: [
          for (final path in ['/home', '/expense', '/calendar', '/more'])
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: path,
                  builder: (_, _) =>
                      path == '/home' ? page() : const SizedBox(),
                ),
              ],
            ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        unreadCountProvider.overrideWith((ref) async => 0),
        hideCardsRepositoryProvider.overrideWith(
          (ref) async => OkHideCardsRepository(),
        ),
        assetSummaryProvider.overrideWith(
          (ref, key) async => const AssetSummary(
            netWorth: 476000,
            totalAssets: 488000,
            totalDebt: 12000,
          ),
        ),
        rangeSummaryProvider.overrideWith(
          (ref, r) async => RangeSummary(
            startDate: r.startDate,
            endDate: r.endDate,
            totalExpense: 98765432,
            categoryBreakdown: const [
              CategoryBreakdown(
                categoryRowId: 1,
                categoryName: _long,
                expenseType: 'EXPENSE',
                totalAmount: 98765432,
              ),
            ],
          ),
        ),
        monthExpensesProvider.overrideWith(
          (ref, key) async => const <Expense>[],
        ),
        categoriesProvider.overrideWith(
          (ref) async => const [
            ExpenseCategory(
              rowId: 1,
              categoryName: _long,
              expenseType: 'EXPENSE',
            ),
          ],
        ),
        monthBudgetsProvider.overrideWith((ref, key) async => const <Budget>[]),
        dashboardSummaryProvider.overrideWith(
          (ref) async => DashboardSummary.fromJson(const {
            'todoSummary': {'overDueCount': 0},
            'upcomingEvents': <Object>[],
            'recentTodos': <Object>[],
          }),
        ),
      ],
      child: RepaintBoundary(
        key: offlineShotKey,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          routerConfig: router,
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

/// [target] 의 아래 끝([bottom]) 또는 위 끝([top])이 그 화면 높이에 오게 민다. 메뉴 막대는 펼친 채([compact] 면 줄인 채)로 둔다.
Future<void> _place(
  WidgetTester tester,
  Finder target, {
  double? bottom,
  double? top,
  bool compact = false,
}) async {
  final position = Scrollable.of(tester.element(target)).position;
  final r = tester.getRect(target);
  final by = bottom != null ? r.bottom - bottom : r.top - top!;
  final to = (position.pixels + by).clamp(
    position.minScrollExtent,
    position.maxScrollExtent,
  );
  // 지나쳤다 돌아온다 — 위로 되돌리면 바가 펴지고, 내리기만 하면 줄어든다
  position.jumpTo(
    compact ? to - 100 : (to + 100).clamp(0, position.maxScrollExtent),
  );
  position.jumpTo(to);
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

/// 차트를 짚는다 — 도넛은 고리의 [lower] 쪽, 나머지는 아래(위)쪽 칸.
Future<void> _touch(WidgetTester tester, {required bool lower}) async {
  final pie = find.byType(PieChart);
  if (pie.evaluate().isNotEmpty) {
    final r = tester.getRect(pie);
    await tester.tapAt(r.center + Offset(0, r.height * (lower ? 0.42 : -0.42)));
  } else if (find.byType(PHeatmap).evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const ValueKey('chart-heatmap-cell-0-2')));
  } else {
    final r = tester.getRect(
      find.byWidgetPredicate((w) => w is BarChart || w is LineChart),
    );
    await tester.tapAt(
      Offset(r.center.dx + 12, lower ? r.bottom - 40 : r.top + 30),
    );
  }
  await tester.pump();
  await tester.pump();
}

/// 이름이 "…" 로 줄었는가.
bool _nameCut(WidgetTester tester) => tester
    .renderObject<RenderParagraph>(
      find.descendant(of: _label.first, matching: find.byType(RichText)),
    )
    .didExceedMaxLines;

/// 금액은 줄지 않고 놓일 자리 안에 다 있다.
void _expectAmounts(WidgetTester tester, double top, double bottom) {
  for (var i = 0; i < _value.evaluate().length; i++) {
    final r = tester.getRect(_value.at(i));
    expect(r.bottom, lessThanOrEqualTo(bottom), reason: '금액이 가려진다');
    expect(r.top, greaterThanOrEqualTo(top), reason: '금액이 가려진다');
    expect(
      tester
          .renderObject<RenderParagraph>(
            find.descendant(of: _value.at(i), matching: find.byType(RichText)),
          )
          .didExceedMaxLines,
      isFalse,
    );
  }
}

void main() {
  setUpAll(() async {
    await loadRealFonts();
    await loadOfflineShotFonts();
  });

  for (final MapEntry(key: name, value: chart) in _charts.entries) {
    for (final scale in [1.0, 2.0, 3.12]) {
      testWidgets(
        '① $name · 글자 ${(scale * 100).round()}% — 바 바로 위에서 짚어도 바 위 8',
        (tester) async {
          await _shell(tester, chart: chart(), scale: scale);
          final nav = tester.getRect(_nav);
          final head = tester.getRect(find.byKey(_head));
          await _place(
            tester,
            find.byKey(const ValueKey('chart')),
            bottom: nav.top + 4,
          );
          expect(tester.getRect(_nav), nav, reason: '바가 펼친 채여야 한다');
          await _touch(tester, lower: true);
          expect(tester.takeException(), isNull);
          final tip = tester.getRect(_tip);
          expect(tip.bottom, lessThanOrEqualTo(nav.top - 8 + 0.01));
          expect(tip.top, greaterThanOrEqualTo(head.bottom + 8 - 0.01));
          _expectAmounts(tester, head.bottom, nav.top);
          expect(_nameCut(tester), isFalse, reason: '자리가 넉넉하면 이름을 줄이지 않는다');
        },
      );

      testWidgets(
        '① $name · 글자 ${(scale * 100).round()}% — 머리 바로 아래에서 짚어도 머리 아래 8',
        (tester) async {
          await _shell(tester, chart: chart(), scale: scale);
          final head = tester.getRect(find.byKey(_head));
          await _place(
            tester,
            find.byKey(const ValueKey('chart')),
            top: head.bottom - 4,
          );
          await _touch(tester, lower: false);
          expect(tester.takeException(), isNull);
          final tip = tester.getRect(_tip);
          expect(tip.top, greaterThanOrEqualTo(head.bottom + 8 - 0.01));
          expect(tip.bottom, lessThanOrEqualTo(tester.getRect(_nav).top - 8));
        },
      );
    }
  }

  testWidgets('② 다 안 들어가면 이름을 한 줄로 줄이고 금액은 다 보인다', (tester) async {
    await _shell(
      tester,
      chart: _charts['도넛']!(),
      scale: 3.12,
      size: const Size(402, 520),
    );
    final nav = tester.getRect(_nav);
    final head = tester.getRect(find.byKey(_head));
    await _place(
      tester,
      find.byKey(const ValueKey('chart')),
      bottom: nav.top - 4,
    );
    await _touch(tester, lower: true);
    expect(tester.takeException(), isNull);
    expect(_nameCut(tester), isTrue);
    final tip = tester.getRect(_tip);
    expect(tip.bottom, lessThanOrEqualTo(nav.top - 8 + 0.01));
    expect(tip.top, greaterThanOrEqualTo(head.bottom + 8 - 0.01));
    _expectAmounts(tester, head.bottom, nav.top);
    expect(
      tester.widget<Text>(_label).semanticsLabel,
      _long,
      reason: '읽는 이름은 온전하다',
    );
  });

  // 예산 "최근 6개월 이행률" — 화면 맨 아래 차트라 화면을 더 올릴 수 없고, 툴팁은 머리 + 세 줄(% · 지출 · 한도)이다
  // (QA iOS 최대 글자 — 마지막 "한도" 금액이 메뉴 막대에 가렸다). 머리 150 = 그림의 상단 바 아래 탭 높이
  for (final (size, safe) in [
    (const Size(402, 874), const EdgeInsets.only(top: 59, bottom: 34)),
    (const Size(375, 667), const EdgeInsets.only(top: 20)),
  ]) {
    testWidgets(
      '예산 이행률 · ${size.width.round()}×${size.height.round()} · 글자 312% — 세 금액이 다 보인다',
      (tester) async {
        _headHeight = 92;
        addTearDown(() => _headHeight = 48);
        await _shell(
          tester,
          scale: 3.12,
          size: size,
          safe: safe,
          chart: PBarChart(
            label: '최근 6개월 예산 이행률',
            categories: const ['7월', '8월', '9월', '10월', '11월', '12월'],
            height: 180,
            showValueAxis: false,
            referenceLines: const [100],
            valueFormatter: (v) => '${v.round()}%',
            tooltipFooter: (i) => const [
              (name: '지출', value: '269,135,689원'),
              (name: '한도', value: '299,135,689원'),
            ],
            series: const [
              PChartSeries(
                key: 'percent',
                label: '한도 대비',
                color: PChartColor.blue,
                values: [90, 90, 90, 90, 90, 90],
              ),
            ],
          ),
        );
        final nav = tester.getRect(_nav);
        final head = tester.getRect(find.byKey(_head));
        await _place(
          tester,
          find.byKey(const ValueKey('chart')),
          bottom: nav.top - 14,
        );
        final chart = tester.getRect(find.byType(BarChart));
        await tester.tapAt(Offset(chart.right - 24, chart.bottom - 50));
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull);
        await offlineShot(tester, 'budget_${size.height.round()}');
        final tip = tester.getRect(_tip);
        expect(_value, findsNWidgets(3));
        expect(tip.bottom, lessThanOrEqualTo(nav.top - 8 + 0.01));
        if (size.height > 700) {
          expect(tip.top, greaterThanOrEqualTo(head.bottom + 8 - 0.01));
          _expectAmounts(tester, head.bottom, nav.top);
        } else {
          // 낮은 화면은 이름을 줄여도 머리 아래에 안 들어간다(474 > 403) — 아래 끝에 맞추고 위가 탭 줄 위로 올라온다.
          // 그래도 상단 바 아래라 세 금액이 다 보인다
          expect(tip.bottom, closeTo(nav.top - 8, 0.01));
          _expectAmounts(tester, head.top, nav.top);
        }
      },
    );
  }

  testWidgets('② 줄여도 안 들어가는 아주 낮은 화면 — 금액 줄이 보이게 아래 끝에', (tester) async {
    await _shell(
      tester,
      chart: _charts['도넛']!(),
      scale: 3.12,
      size: const Size(402, 360),
    );
    final nav = tester.getRect(_nav);
    await _place(
      tester,
      find.byKey(const ValueKey('chart')),
      bottom: nav.top + 40,
    );
    final pie = tester.getRect(find.byType(PieChart));
    await tester.tapAt(pie.center + Offset(0, -pie.height * 0.42));
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.getRect(_tip).bottom, closeTo(nav.top - 8, 0.01));
    expect(tester.getRect(_value).bottom, lessThan(nav.top - 8));
  });

  testWidgets('③ 줄어든 바면 그 윗변까지 쓴다', (tester) async {
    await _shell(tester, chart: _charts['도넛']!(), scale: 3.12);
    final open = tester.getRect(_nav);
    await tester.drag(
      find.byKey(const ValueKey('body')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    final nav = tester.getRect(_nav);
    expect(nav.top, greaterThan(open.top), reason: '내리면 바가 줄어든다');
    await _place(
      tester,
      find.byKey(const ValueKey('chart')),
      bottom: nav.top - 4,
      compact: true,
    );
    await _touch(tester, lower: true);
    expect(
      tester.getRect(_tip).bottom,
      closeTo(tester.getRect(_nav).top - 8, 0.01),
    );
  });

  testWidgets('③ 바가 없는 화면은 화면 아래 끝에서 8', (tester) async {
    tester.view.physicalSize = const Size(402, 874) * 2;
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 3.12;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: Scaffold(body: _Body(_charts['도넛']!())),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await _place(tester, find.byKey(const ValueKey('chart')), bottom: 870);
    await _touch(tester, lower: true);
    expect(tester.getRect(_tip).bottom, closeTo(874 - 8, 0.01));
  });

  for (final scale in [1.0, 2.0, 3.12]) {
    testWidgets('홈 도넛 · 글자 ${(scale * 100).round()}% — 메뉴 막대에 가리지 않는다', (
      tester,
    ) async {
      await _shell(tester, scale: scale);
      final nav = tester.getRect(_nav);
      await tester.scrollUntilVisible(
        find.byType(PieChart),
        200,
        scrollable: find
            .descendant(
              of: find.byType(DashboardScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      // 목록이 보이는 만큼만 만들어 높이가 뒤늦게 정해진다 — 자리가 잡힐 때까지 되풀이한다
      for (var i = 0; i < 4; i++) {
        await _place(tester, find.byType(PieChart), bottom: nav.top - 6);
      }
      expect(
        tester.getRect(find.byType(PieChart)).bottom,
        closeTo(nav.top - 6, 5),
        reason: '도넛이 막대 바로 위에 있어야 시험이 뜻이 있다',
      );
      await _touch(tester, lower: true);
      expect(tester.takeException(), isNull);
      if (offlineShotOut != null) {
        debugDisableShadows = false;
        tester.renderObject(_tip).markNeedsPaint();
        await tester.pump();
      }
      await offlineShot(tester, 'home_${(scale * 100).round()}');
      debugDisableShadows = true;
      expect(
        tester.getRect(_tip).bottom,
        lessThanOrEqualTo(tester.getRect(_nav).top - 8 + 0.01),
      );
      _expectAmounts(tester, 0, tester.getRect(_nav).top);
    });
  }

  for (final (scale, name) in [(1.0, '식비'), (1.0, _long), (3.12, _long)]) {
    testWidgets('④ 네모는 이름 첫 줄의 가운데 · 글자 ${(scale * 100).round()}% · "$name"', (
      tester,
    ) async {
      await _shell(
        tester,
        chart: PDonutChart(
          label: '카테고리',
          diameter: 120,
          slices: [
            PDonutSlice(
              key: 'a',
              label: name,
              amount: 98765432,
              color: PChartColor.orange,
            ),
          ],
        ),
        scale: scale,
      );
      await _place(tester, find.byKey(const ValueKey('chart')), top: 300);
      await _touch(tester, lower: true);
      final p = tester.renderObject<RenderParagraph>(
        find.descendant(of: _label, matching: find.byType(RichText)),
      );
      final line = p.getFullHeightForCaret(const TextPosition(offset: 0));
      final box = tester.getRect(_label);
      expect(
        tester.getRect(_swatch).center.dy,
        closeTo(box.top + line / 2, 0.6),
      );
      if (name == _long) {
        expect(box.height, greaterThan(line * 1.5), reason: '이름이 여러 줄');
      } else {
        expect(
          tester.getRect(_swatch).center.dy,
          box.center.dy,
          reason: '한 줄이면 가운데 맞춤 그대로',
        );
      }
    });
  }
}
