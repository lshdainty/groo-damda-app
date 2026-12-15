// 할부 줄 영어 글 — "3 months · About ₩1,833 a month"(웹 TxStep2 와 같은 꼴).
//
// 잠그는 것: 한 달 몫은 ₩ 를 붙인 원 단위 돈(krwWithUnit)이고, 이어 붙인 메타 줄이라 뒤 칸도 대문자("About"), 개월 수는 앞 칸에만
// 한 번 쓴다. 한 달 몫은 원 단위 버림(amountInt ~/ 개월 — 5,000 ÷ 3 = 1,666, 웹도 같은 셈).
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/data/expense_repository.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/expense/presentation/add_tx_sheet.dart';
import 'package:groo_damda_app/features/expense_split/application/expense_split_providers.dart';
import 'package:groo_damda_app/features/preset/application/preset_providers.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import '../../support/plain_text.dart';

const _cat = ExpenseCategory(
  rowId: 5,
  categoryName: '식비',
  expenseType: 'EXPENSE',
  sortOrder: 0,
  icon: 'utensils',
  color: '#2c70bf',
);

const _card = Asset(
  rowId: 12,
  assetName: '현대카드',
  assetType: 'CREDIT_CARD',
  balance: -1000,
  isIncludedInTotal: 'Y',
);

Expense _installTx(int amount) => Expense(
  rowId: 78,
  categoryRowId: 5,
  assetRowId: 12,
  expenseType: 'EXPENSE',
  amount: amount,
  expenseDate: '2026-10-20T12:00:00',
  merchant: '가전',
  paymentMethod: 'CARD',
  installmentMonths: 3,
);

/// 할부 3개월 거래를 영어로 고쳐 쓰기 시트에 열고 할부 줄 글을 돌려준다.
Future<String> _installmentRow(WidgetTester tester, int amount) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  // 돈 · 숫자 포맷터는 전역 로케일을 읽는다(앱은 MaterialApp.builder 의 syncIntlLocale)
  Intl.defaultLocale = 'en';
  addTearDown(() => Intl.defaultLocale = null);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        categoriesProvider.overrideWith((ref) => Future.value([_cat])),
        assetsProvider.overrideWith((ref) => Future.value([_card])),
        presetListProvider.overrideWith((ref) async => const []),
        expenseRepositoryProvider.overrideWith(
          (ref) async => ExpenseRepository(Dio()),
        ),
        assetRepositoryProvider.overrideWith(
          (ref) async => AssetRepository(Dio()),
        ),
        expenseSplitsProvider.overrideWith((ref, id) async => const []),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showAddTxSheet(ctx, edit: _installTx(amount)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
  final row = find.byKey(const ValueKey('tx-row-installment'));
  expect(row, findsOneWidget);
  final texts = tester
      .widgetList<Text>(find.descendant(of: row, matching: find.byType(Text)))
      .map((t) => plainOf(t.data ?? t.textSpan?.toPlainText() ?? ''))
      .where((s) => s.contains('·'))
      .toList();
  expect(texts, hasLength(1));
  return texts.single;
}

void main() {
  testWidgets('영어 — 한 달 몫에 ₩ 를 붙이고 개월 수는 한 번만', (tester) async {
    final row = await _installmentRow(tester, 5500);
    expect(row, contains('₩'));
    expect(row, contains('About ₩'));
    expect(row, '3 months · About ₩1,833 a month');
    expect('months'.allMatches(row), hasLength(1));
  });

  testWidgets('영어 — 한 달 몫은 원 단위 버림(5,000 ÷ 3 = 1,666, 웹과 같은 셈)', (
    tester,
  ) async {
    final row = await _installmentRow(tester, 5000);
    expect(row, '3 months · About ₩1,666 a month');
  });
}
