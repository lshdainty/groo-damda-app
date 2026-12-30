// 예산 — 설정 > 금액 가리기 > "지출 거래"(kind.expense)를 켜면 예산 화면 · 예산 관리의 금액(쓴 돈 · 한도 · 남은 돈 · 할당 가능 ·
// 하루 평균 · 지킨 달)도 가린다. 모두 지출 금액이다(홈 #816 의 예산 카드와 같은 규칙). 낭독 글(의미 나무 — 막대의 label · value
// 포함)에도 금액이 없어야 한다. 막대 길이 · 퍼센트는 그대로. 수입 거래(kind.income)만 가리면 그대로다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/budget/application/budget_providers.dart';
import 'package:groo_damda_app/features/budget/domain/budget.dart';
import 'package:groo_damda_app/features/budget/domain/budget_compliance.dart';
import 'package:groo_damda_app/features/budget/presentation/budget_screen.dart';
import 'package:groo_damda_app/features/budget/presentation/budget_settings_screen.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/stats/application/stats_providers.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

import '../../support/plain_text.dart';
import '../../support/semantics.dart';

const _mask = '••••';

final _cats = [
  const ExpenseCategory(rowId: 7, categoryName: '주거', expenseType: 'EXPENSE'),
  const ExpenseCategory(rowId: 8, categoryName: '식비', expenseType: 'EXPENSE'),
];

List<Budget> _budgets(int y, int m) => [
  Budget(rowId: 1, budgetAmount: 9876500000, budgetYear: y, budgetMonth: m),
  Budget(
    rowId: 2,
    categoryRowId: 7,
    budgetAmount: 8765400000,
    budgetYear: y,
    budgetMonth: m,
  ),
  Budget(
    rowId: 3,
    categoryRowId: 8,
    budgetAmount: 7654300000,
    budgetYear: y,
    budgetMonth: m,
  ),
];

RangeSummary _summary(String s, String e) => RangeSummary(
  startDate: s,
  endDate: e,
  totalExpense: 6543210987,
  totalIncome: 5432109876,
  categoryBreakdown: const [
    CategoryBreakdown(
      categoryRowId: 7,
      expenseType: 'EXPENSE',
      totalAmount: 4321098765,
    ),
    CategoryBreakdown(
      categoryRowId: 8,
      expenseType: 'EXPENSE',
      totalAmount: 2222112222,
    ),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  Set<String> hidden = const {},
}) async {
  tester.view.physicalSize = const Size(360, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        hideCardProvider.overrideWith((ref, card) => hidden.contains(card)),
        monthBudgetsProvider.overrideWith(
          (ref, key) async => _budgets(key.year, key.month),
        ),
        rangeSummaryProvider.overrideWith(
          (ref, r) async => _summary(r.startDate, r.endDate),
        ),
        categoriesProvider.overrideWith((ref) async => _cats),
        budgetComplianceProvider.overrideWith(
          (ref, months) async => const [
            BudgetComplianceMonth(
              year: 2026,
              month: 9,
              totalLimit: 3456700000,
              totalSpent: 2345600000,
            ),
            BudgetComplianceMonth(
              year: 2026,
              month: 10,
              totalLimit: 3456700000,
              totalSpent: 4567800000,
            ),
          ],
        ),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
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

/// 원 금액(숫자 바로 뒤 "원") · 시험 자료의 큰 숫자(쉼표 · 원 없이 낭독 값에 들어간 경우까지).
final _amount = RegExp(r'\d원|\d{1,3}(,\d{3}){2,}|\d{7,}');

const _screens = {'예산 화면': BudgetScreen(), '예산 관리': BudgetSettingsScreen()};

void main() {
  for (final MapEntry(key: name, value: screen) in _screens.entries) {
    testWidgets('$name — 지출 거래를 가리면 화면 · 낭독 글에 금액이 없다', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, screen, hidden: {'kind.expense'});
      final texts = _texts(tester);
      expect(texts.where(_amount.hasMatch).toList(), isEmpty);
      expect(texts.any((t) => t.contains(_mask)), isTrue);
      // 지킨 달 막대의 숨은 표도 읽히고, 거기서도 금액은 점이다
      for (final t in expectChartTablesSpoken(
        tester,
        count: screen is BudgetScreen ? 1 : 0,
      )) {
        expect(t, contains(_mask));
        expect(_amount.hasMatch(t), isFalse);
      }
      handle.dispose();
    });

    testWidgets('$name — 수입 거래만 가리면 그대로', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, screen, hidden: {'kind.income'});
      final texts = _texts(tester);
      expect(texts.where((t) => t.contains(_mask)), isEmpty);
      expect(texts.any(_amount.hasMatch), isTrue);
      for (final t in expectChartTablesSpoken(
        tester,
        count: screen is BudgetScreen ? 1 : 0,
      )) {
        expect(_amount.hasMatch(plainOf(t)), isTrue);
      }
      handle.dispose();
    });
  }
}
