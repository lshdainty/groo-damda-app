// 당겨서 새로 고치면 **그 화면이 그리는 자료를 모두** 새로 받고, 모두 끝난 뒤에 도는 표시가 사라진다(QA 2027-01-01).
//
// 가계부를 당기면 거래(`/expenses`)만 다시 받고 이체(`/asset-transfers`)는 받지 않아, 웹에서 넣은 이체가 당겨도 보이지
// 않았다. 화면이 읽는 조회와 당겨서 새로 고침이 비우는 조회를 따로 적어 두어 어긋난 것이라, 화면마다 셋을 잰다.
// 1. 화면을 열 때 받은 조회를 당기면 모두 한 번 더 받는다
// 2. 그 가운데 하나라도 안 끝났으면 표시가 계속 돈다
// 3. 하나만 실패해도 "새로 고치지 못했어요." 로 알리고 나머지는 새 값이 보인다
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_summary.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/asset/domain/net_worth_point.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_screen.dart';
import 'package:groo_damda_app/features/budget/application/budget_providers.dart';
import 'package:groo_damda_app/features/budget/domain/budget.dart';
import 'package:groo_damda_app/features/budget/domain/budget_compliance.dart';
import 'package:groo_damda_app/features/budget/presentation/budget_screen.dart';
import 'package:groo_damda_app/features/budget/presentation/budget_settings_screen.dart';
import 'package:groo_damda_app/features/dashboard/application/dashboard_providers.dart';
import 'package:groo_damda_app/features/dashboard/domain/dashboard_summary.dart';
import 'package:groo_damda_app/features/dashboard/presentation/dashboard_screen.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/expense/presentation/expense_screen.dart';
import 'package:groo_damda_app/features/saving_goal/application/saving_goal_providers.dart';
import 'package:groo_damda_app/features/saving_goal/domain/saving_goal.dart';
import 'package:groo_damda_app/features/stats/application/stats_providers.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/pull_to_refresh/p_pull_to_refresh.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';

import '../../support/offline_shot.dart';
import '../../support/plain_text.dart';

const _failedText = '새로 고치지 못했어요.';

String _d(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String get _firstOfMonth {
  final now = DateTime.now();
  return _d(DateTime(now.year, now.month));
}

String _month(int year, int month) {
  final now = DateTime.now();
  return year == now.year && month == now.month ? '이번 달' : '지난달';
}

String _range(String? start) =>
    start == null || start.compareTo(_firstOfMonth) >= 0 ? '이번 기간' : '앞 기간';

/// 서버 대역 — 조회마다 몇 번 받았는지 세고, 하나를 골라 멈추거나([hold]) 실패시킨다([failing]).
class _Server {
  final Map<String, int> calls = {};
  final Set<String> failing = {};
  final Map<String, Completer<void>> _gates = {};

  /// 올리면 다음 조회부터 바뀐 값을 준다(웹에서 고친 것처럼).
  int version = 1;

  void hold(String name) => _gates[name] = Completer<void>();
  void release(String name) => _gates.remove(name)!.complete();

  Future<T> get<T>(String name, T Function() value) async {
    calls[name] = (calls[name] ?? 0) + 1;
    final gate = _gates[name];
    if (gate != null) await gate.future;
    if (failing.contains(name)) throw Exception('500');
    return value();
  }
}

const _cats = [
  ExpenseCategory(rowId: 1, categoryName: '식비', expenseType: 'EXPENSE'),
];

Future<_Server> _pump(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(390 * 2, 844 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(const <String, Object>{});
  final s = _Server();
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        hideCardProvider.overrideWith((ref, card) => false),
        categoriesProvider.overrideWith((ref) => s.get('카테고리', () => _cats)),
        monthExpensesProvider.overrideWith(
          (ref, k) => s.get(
            '거래 ${_month(k.year, k.month)}',
            () => [
              if (_month(k.year, k.month) == '이번 달')
                Expense(
                  rowId: 1,
                  expenseType: 'EXPENSE',
                  amount: 12000,
                  merchant: '점심 ${s.version}호점',
                  expenseDate: '${_firstOfMonth}T00:00:00',
                  categoryRowId: 1,
                  categoryName: '식비',
                ),
            ],
          ),
        ),
        assetTransfersProvider.overrideWith(
          (ref, k) => s.get(
            '이체',
            () => [
              for (var i = 1; i < s.version; i++)
                AssetTransfer(
                  rowId: i,
                  fromAssetRowId: 1,
                  fromAssetName: '월급 통장',
                  toAssetRowId: 2,
                  toAssetName: '비상금',
                  amount: 300000,
                  description: '웹에서 넣은 이체',
                  transferDate: '${_firstOfMonth}T00:00:00',
                ),
            ],
          ),
        ),
        assetsProvider.overrideWith(
          (ref) => s.get(
            '자산 목록',
            () => const [
              Asset(rowId: 1, assetName: '월급 통장', assetType: 'BANK_ACCOUNT'),
            ],
          ),
        ),
        assetSummaryProvider.overrideWith(
          (ref, k) => s.get('순자산', () => const AssetSummary()),
        ),
        netWorthTrendProvider.overrideWith(
          (ref, months) => s.get('순자산 추이', () => const <NetWorthPoint>[]),
        ),
        investmentValuationMapProvider.overrideWith(
          (ref) => s.get('평가액', () => const <int, InvestmentValuation>{}),
        ),
        valuationPricesProvider.overrideWith((ref) => null),
        savingGoalListProvider.overrideWith(
          (ref) => s.get('저축 목표', () => const <SavingGoal>[]),
        ),
        dashboardSummaryProvider.overrideWith(
          (ref) => s.get(
            '일정 · 할 일',
            () => DashboardSummary.fromJson(const {
              'todoSummary': <String, dynamic>{},
            }),
          ),
        ),
        rangeSummaryProvider.overrideWith(
          (ref, r) => s.get(
            '기간 합계 ${_range(r.startDate)}',
            () => RangeSummary(startDate: r.startDate, endDate: r.endDate),
          ),
        ),
        rangeExpensesProvider.overrideWith(
          (ref, r) =>
              s.get('기간 거래 ${_range(r.startDate)}', () => const <Expense>[]),
        ),
        heatmapProvider.overrideWith(
          (ref, r) => s.get('요일 · 시간', () => const <HeatmapCell>[]),
        ),
        merchantSummaryProvider.overrideWith(
          (ref, r) => s.get('거래처', () => const <MerchantSummary>[]),
        ),
        monthlyTrendProvider.overrideWith(
          (ref, m) => s.get('최근 6개월', () => const <MonthlyTrend>[]),
        ),
        monthBudgetsProvider.overrideWith(
          (ref, k) =>
              s.get('예산 ${_month(k.year, k.month)}', () => const <Budget>[]),
        ),
        budgetComplianceProvider.overrideWith(
          (ref, m) => s.get('지킨 달', () => const <BudgetComplianceMonth>[]),
        ),
        budgetAlertThresholdProvider.overrideWith(
          (ref) => s.get('경고 기준', () => 85),
        ),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (context, child) =>
            PSnackbarHost(closeLabel: '닫기', child: child!),
        home: Scaffold(body: screen),
      ),
    ),
  );
  await _settle(tester);
  return s;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// 목록 맨 위에서 손가락으로 끌어 문턱(88)을 넘긴 뒤 놓는다.
Future<void> _pull(WidgetTester tester) async {
  final box = tester.getRect(find.byType(PPullToRefresh));
  final g = await tester.startGesture(Offset(box.center.dx, box.top + 260));
  await g.moveBy(const Offset(0, 24));
  await tester.pump();
  await g.moveBy(const Offset(0, 200));
  await tester.pump();
  await g.up();
  await _settle(tester);
}

bool _spinning(WidgetTester tester) =>
    tester.state<PPullToRefreshState>(find.byType(PPullToRefresh)).state ==
    PPullToRefreshPhase.refreshing;

typedef _Case = ({String name, Widget screen, String? tab, Set<String> shown});

final List<_Case> _cases = [
  (
    name: '가계부',
    screen: const ExpenseScreen(),
    tab: null,
    shown: {'카테고리', '거래 이번 달', '거래 지난달', '이체', '자산 목록'},
  ),
  (
    name: '자산',
    screen: const AssetScreen(),
    tab: null,
    shown: {'자산 목록', '순자산', '순자산 추이', '평가액', '저축 목표'},
  ),
  (
    name: '홈',
    screen: const DashboardScreen(),
    tab: null,
    shown: {
      '카테고리',
      '거래 이번 달',
      '순자산',
      '일정 · 할 일',
      '기간 합계 이번 기간',
      '기간 합계 앞 기간',
      '예산 이번 달',
    },
  ),
  (
    name: '통계 카테고리',
    screen: const StatsScreen(),
    tab: null,
    shown: {
      '카테고리',
      '기간 합계 이번 기간',
      '기간 합계 앞 기간',
      '기간 거래 이번 기간',
      '거래처',
      '요일 · 시간',
    },
  ),
  (
    name: '통계 추이',
    screen: const StatsScreen(),
    tab: '추이',
    shown: {'카테고리', '기간 합계 이번 기간', '기간 거래 이번 기간'},
  ),
  (
    name: '통계 비교',
    screen: const StatsScreen(),
    tab: '비교',
    shown: {'카테고리', '기간 합계 이번 기간', '기간 합계 앞 기간', '기간 거래 이번 기간', '기간 거래 앞 기간'},
  ),
  (
    name: '통계 고정 · 변동',
    screen: const StatsScreen(),
    tab: '고정 · 변동',
    shown: {'카테고리', '기간 합계 이번 기간', '최근 6개월'},
  ),
  (
    name: '예산',
    screen: const BudgetScreen(),
    tab: null,
    shown: {'카테고리', '예산 이번 달', '기간 합계 이번 기간', '지킨 달', '경고 기준'},
  ),
  (
    name: '예산 관리',
    screen: const BudgetSettingsScreen(),
    tab: null,
    shown: {'카테고리', '예산 이번 달', '예산 지난달', '기간 합계 이번 기간'},
  ),
];

Future<_Server> _open(WidgetTester tester, _Case c) async {
  final s = await _pump(tester, c.screen);
  if (c.tab != null) {
    await tester.tap(findPlain(c.tab!).first);
    await _settle(tester);
  } else {
    // 탭이 하나인 화면은 열 때 받은 조회가 곧 그리는 자료다 — 화면이 새 조회를 읽으면 여기서 먼저 떨어진다
    expect(s.calls.keys.toSet(), c.shown, reason: '${c.name} 화면이 읽는 조회');
  }
  return s;
}

void main() {
  for (final c in _cases) {
    testWidgets('${c.name} — 당기면 화면이 그리는 자료를 모두 새로 받는다', (tester) async {
      final s = await _open(tester, c);
      final before = Map.of(s.calls);
      await _pull(tester);
      expect(
        {
          for (final name in c.shown)
            if ((s.calls[name] ?? 0) <= (before[name] ?? 0)) name,
        },
        isEmpty,
        reason: '당겨도 새로 받지 않은 자료',
      );
      expect(_spinning(tester), isFalse);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('${c.name} — 자료가 모두 끝난 뒤에 도는 표시가 사라진다', (tester) async {
      final s = await _open(tester, c);
      final early = <String>{};
      for (final name in c.shown) {
        s.hold(name);
        await _pull(tester);
        if (!_spinning(tester)) early.add(name);
        s.release(name);
        await _settle(tester);
        expect(_spinning(tester), isFalse, reason: '$name 까지 끝났다');
      }
      expect(early, isEmpty, reason: '받는 중인데 표시가 먼저 사라진 자료');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('${c.name} — 하나만 실패해도 새로 고치지 못했다고 알린다', (tester) async {
      final s = await _open(tester, c);
      final silent = <String>{};
      for (final name in c.shown) {
        s.failing.add(name);
        await _pull(tester);
        if (findPlain(_failedText).evaluate().isEmpty) silent.add(name);
        s.failing.remove(name);
        // 알림이 스스로 사라질 때까지
        await tester.pump(const Duration(seconds: 10));
        await _settle(tester);
        expect(findPlain(_failedText), findsNothing);
      }
      expect(silent, isEmpty, reason: '실패했는데 알리지 않은 자료');
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('가계부 — 웹에서 넣은 이체가 당기면 보인다', (tester) async {
    await loadOfflineShotFonts();
    final s = await _open(tester, _cases.first);
    expect(findPlainContaining('웹에서 넣은 이체'), findsNothing);
    s.version = 2;
    await _pull(tester);
    await offlineShotScreen(tester, 'ledger_pull_transfer');
    expect(findPlainContaining('웹에서 넣은 이체'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('가계부 — 이체만 실패하면 거래는 새 값이 보인다', (tester) async {
    final s = await _open(tester, _cases.first);
    expect(findPlainContaining('점심 1호점'), findsOneWidget);
    s
      ..version = 2
      ..failing.add('이체');
    await _pull(tester);
    expect(findPlainContaining('점심 2호점'), findsOneWidget);
    expect(findPlain(_failedText), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
