// 통계 › 추이 — 수입 · 지출 이중 축 선 차트는 금액마다 제 종류를 따른다(디자인시스템 판정 2026-12-30 ②): 가린 쪽만 ••••.
// 지출만 가리면 오른쪽(지출) 눈금 · 툴팁의 지출 값만 점이고 왼쪽(수입) 눈금 · 수입 값은 그대로 — 범례의 수입 금액과 어긋나지
// 않는다. 수입만 가리면 반대. 화면 카드(stats.trend)를 가리면 둘 다 점. 낭독 글(의미 나무)에도 가린 쪽 금액이 없다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/stats/application/stats_providers.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_screen.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';

import '../../support/plain_text.dart';
import '../../support/stats_fixtures.dart' as fx;

const _mask = '••••';

Future<void> _pumpTrend(WidgetTester tester, Set<String> hidden) async {
  tester.view.physicalSize = const Size(360, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        hideCardProvider.overrideWith((ref, card) => hidden.contains(card)),
        categoriesProvider.overrideWith((ref) async => fx.cats),
        rangeSummaryProvider.overrideWith(
          (ref, r) async =>
              fx.summary(fx.Scenario.normal, r.startDate, r.endDate),
        ),
        rangeExpensesProvider.overrideWith(
          (ref, k) async =>
              fx.expenses(fx.Scenario.normal, k.startDate, k.endDate),
        ),
        merchantSummaryProvider.overrideWith(
          (ref, r) async => fx.merchants(fx.Scenario.normal),
        ),
        heatmapProvider.overrideWith(
          (ref, r) async => fx.heat(fx.Scenario.normal),
        ),
        monthlyTrendProvider.overrideWith(
          (ref, m) async => fx.trend(fx.Scenario.normal),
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
  await tester.tap(findText('추이').first);
  await tester.pumpAndSettle();
}

Finder get _line => find.byType(PLineChart);

/// 차트 안 눈금 글 — 왼쪽 축(차트 가운데보다 왼쪽) · 오른쪽 축으로 나눈다. 가로 눈금(날짜)은 아래 줄이라 뺀다.
({List<String> left, List<String> right}) _axisTexts(WidgetTester tester) {
  final box = tester.getRect(_line);
  final left = <String>[];
  final right = <String>[];
  for (final e
      in find.descendant(of: _line, matching: find.byType(Text)).evaluate()) {
    final w = e.widget as Text;
    final t = plainOf(w.data ?? w.textSpan?.toPlainText() ?? '');
    final r = tester.getRect(find.byWidget(w));
    // 가로 눈금(날짜)은 맨 아래 줄 — 세로 눈금만 본다
    if (r.top > box.bottom - 24) continue;
    (r.center.dx < box.center.dx ? left : right).add(t);
  }
  return (left: left, right: right);
}

/// 차트를 눌러 툴팁을 띄우고 줄마다 (이름, 값).
Future<Map<String, String>> _tipRows(WidgetTester tester) async {
  final box = tester.getRect(_line);
  await tester.tapAt(box.center);
  await tester.pump();
  final tip = tester.widget<PChartTooltip>(find.byType(PChartTooltip));
  return {for (final r in tip.rows) r.name: r.value};
}

/// 의미 나무의 글 — 노드 하나에 여러 줄이 합쳐져 있어 줄마다 나눈다.
List<String> _semantics(WidgetTester tester) {
  final out = <String>[];
  void walk(SemanticsNode n) {
    final d = n.getSemanticsData();
    out.addAll([d.label, d.value, d.hint, d.tooltip]);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return [
    for (final t in out)
      for (final line in plainOf(t).split('\n'))
        if (line.isNotEmpty) line,
  ];
}

/// 표 [column] 열의 합계 글 — 낭독 글은 줄째로 견준다. 부분 글자로 찾으면 "2,490,000원" 안의 "90,000원" 처럼 다른 금액에 걸려
/// 날짜에 따라 통과했다 실패했다 한다.
String _total(PChartDataTable table, int column) {
  final sum = table.rows.fold<int>(
    0,
    (a, r) => a + int.parse(r[column].replaceAll(RegExp('[^0-9]'), '')),
  );
  return '${NumberFormat('#,##0').format(sum)}원';
}

void main() {
  testWidgets('지출만 가림 — 오른쪽(지출) 눈금 · 지출 값만 점, 수입 눈금 · 값은 그대로', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpTrend(tester, {'kind.expense'});
    final axis = _axisTexts(tester);
    expect(axis.right, isNotEmpty);
    expect(axis.right, everyElement(_mask));
    expect(axis.left, isNotEmpty);
    expect(axis.left.where((t) => t == _mask), isEmpty);

    final rows = await _tipRows(tester);
    expect(rows['지출'], _mask);
    expect(rows['수입'], isNot(_mask));
    expect(rows['수입'], contains('원'));

    // 표의 지출 열은 점, 낭독 글에는 수입 합계가 그대로 있다
    final table = tester.widget<PChartDataTable>(
      find.byType(PChartDataTable).first,
    );
    for (final row in table.rows) {
      expect(row[2], _mask);
    }
    expect(_semantics(tester), contains(_total(table, 1)));
    handle.dispose();
  });

  testWidgets('수입만 가림 — 왼쪽(수입) 눈금 · 수입 값만 점, 지출 눈금 · 값은 그대로', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpTrend(tester, {'kind.income'});
    final axis = _axisTexts(tester);
    expect(axis.left, isNotEmpty);
    expect(axis.left, everyElement(_mask));
    expect(axis.right, isNotEmpty);
    expect(axis.right.where((t) => t == _mask), isEmpty);

    final rows = await _tipRows(tester);
    expect(rows['수입'], _mask);
    expect(rows['지출'], isNot(_mask));

    final table = tester.widget<PChartDataTable>(
      find.byType(PChartDataTable).first,
    );
    for (final row in table.rows) {
      expect(row[1], _mask);
    }
    expect(_semantics(tester), contains(_total(table, 2)));
    handle.dispose();
  });

  testWidgets('화면 카드를 가리면 양쪽 눈금 · 값 모두 점', (tester) async {
    await _pumpTrend(tester, {'stats.trend'});
    final axis = _axisTexts(tester);
    expect([...axis.left, ...axis.right], everyElement(_mask));
    final rows = await _tipRows(tester);
    expect(rows.values, everyElement(_mask));
  });

  testWidgets('안 가리면 양쪽 모두 금액', (tester) async {
    await _pumpTrend(tester, const {});
    final axis = _axisTexts(tester);
    expect([...axis.left, ...axis.right].where((t) => t == _mask), isEmpty);
    final rows = await _tipRows(tester);
    expect(rows.values.where((v) => v == _mask), isEmpty);
  });
}
