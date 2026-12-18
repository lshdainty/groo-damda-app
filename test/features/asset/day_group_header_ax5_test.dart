// 자산 상세 최근 거래의 날짜 묶음 머리 — QA 앱 4b(덤): iOS en AX5 · 402 폭(안쪽 354)에서 날짜 + 그날 합계 Row 가 15px 넘쳤다
// (`asset_detail_dialog.dart:1830` _DayGroupHeader). 판정: List Header(list.md "오른쪽 동작이 머리 폭의 절반을 넘으면 제목 아래 줄
// 오른쪽 끝으로") — 합계가 날짜 옆에 들지 않으면 날짜 아래 줄 오른쪽 끝으로 내린다. 글은 줄이거나 말줄임하지 않는다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/features/subscription/data/subscription_repository.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import '../../support/plain_text.dart';

const _account = Asset(
  rowId: 233,
  assetName: 'Checking',
  assetType: 'BANK_ACCOUNT',
  balance: 5650,
  isIncludedInTotal: 'Y',
);

String _today() {
  final n = DateTime.now();
  return '${n.year}-${n.month.toString().padLeft(2, '0')}-'
      '${n.day.toString().padLeft(2, '0')}';
}

List<Expense> _recent({required bool income}) => [
  Expense(
    rowId: 1,
    expenseType: 'EXPENSE',
    amount: 1234567,
    description: 'Lunch',
    expenseDate: '${_today()}T00:00:01',
  ),
  if (income)
    Expense(
      rowId: 2,
      expenseType: 'INCOME',
      amount: 3000000,
      description: 'Salary',
      expenseDate: '${_today()}T00:00:02',
    ),
];

Future<void> _pump(
  WidgetTester tester, {
  required double width,
  required double scale,
  required List<Expense> recent,
}) async {
  final saved = Intl.defaultLocale;
  addTearDown(() => Intl.defaultLocale = saved);
  Intl.defaultLocale = 'en';
  tester.view.physicalSize = Size(width, 8000);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        assetsProvider.overrideWith((ref) async => const [_account]),
        myFeaturesProvider.overrideWith(
          (ref) async => const MyFeatures(features: [], connectedBrokers: []),
        ),
        assetBalanceTrendProvider.overrideWith(
          (ref, key) async => const <AssetBalancePoint>[],
        ),
        assetTransfersProvider.overrideWith(
          (ref, key) async => const <AssetTransfer>[],
        ),
        expensesByAssetProvider.overrideWith((ref, key) async => recent),
        assetPeriodExpensesProvider.overrideWith((ref, key) async => const []),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showAssetDetailRich(ctx, _account),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

const _sums = ValueKey('asset-day-sums');

/// 날짜 머리의 그날 합계 글(지출 "−₩1,234,567" · 수입 "+₩3,000,000")의 자리 — 줄의 같은 금액과 헷갈리지 않게 머리 안에서 찾는다.
Rect _sum(WidgetTester tester, String digits) => tester.getRect(
  find.descendant(of: find.byKey(_sums), matching: findTextContaining(digits)),
);

/// 날짜 글의 자리 — 오늘 날짜(en "Fri, Dec 18").
Rect _date(WidgetTester tester) {
  final label = DateFormat('E, MMM d', 'en').format(DateTime.now());
  return tester.getRect(findText(label).first);
}

void main() {
  for (final income in [false, true]) {
    final what = income ? '지출 + 수입' : '지출만';
    testWidgets('AX5 · 402 폭($what) — 날짜 머리가 넘치지 않고 합계가 날짜 아래 줄 오른쪽 끝으로 내려간다', (
      tester,
    ) async {
      await _pump(
        tester,
        width: 402,
        scale: 3.1,
        recent: _recent(income: income),
      );
      expect(tester.takeException(), isNull, reason: '넘침(RenderFlex overflow)');
      final date = _date(tester);
      final spent = _sum(tester, '1,234,567');
      // (시각은 자정 직후 — 지금보다 뒤면 '예정' 이라 합계에서 빠진다)
      // 합계는 날짜 옆에 들지 않아 날짜 아래 줄로 — 오른쪽 끝(안쪽 354 의 끝 = 402 − 24)에 선다
      expect(spent.top, greaterThanOrEqualTo(date.bottom));
      expect(spent.right, closeTo(402 - 24, 0.5));
      // 합계는 화면 안 — 글을 숨기지 않는다
      expect(spent.right, lessThanOrEqualTo(402));
      expect(spent.left, greaterThanOrEqualTo(0));
      if (income) {
        final got = _sum(tester, '3,000,000');
        expect(got.right, lessThanOrEqualTo(402));
        expect(got.left, greaterThanOrEqualTo(0));
      }
    });
  }

  // 시험 글꼴은 글자마다 정사각형이라 실제 글꼴보다 넓다 — 폭 640 에서 한 줄을 본다
  testWidgets('글자 100% — 날짜와 합계가 한 줄(합계는 오른쪽 끝)', (tester) async {
    await _pump(tester, width: 640, scale: 1, recent: _recent(income: true));
    expect(tester.takeException(), isNull);
    final spent = _sum(tester, '1,234,567');
    final got = _sum(tester, '3,000,000');
    final date = _date(tester);
    expect(spent.center.dy, closeTo(got.center.dy, 0.5), reason: '합계 둘이 한 줄');
    expect(spent.right, lessThan(got.left));
    expect(got.center.dy, closeTo(date.center.dy, 1), reason: '날짜와 한 줄');
    expect(got.right, closeTo(640 - 24, 0.5), reason: '오른쪽 끝');
  });
}
