// 하루 안의 차례 — 거래와 이체를 최근 시각부터 섞는다(웹 groupLedgerByDay). 같은 시각이면 거래가 먼저, 거래끼리는 받은 차례.
// 가계부와 자산 상세 최근 거래가 같은 차례를 쓴다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/presentation/expense_screen.dart';
import 'package:groo_damda_app/features/expense/presentation/widgets/expense_row.dart';
import 'package:groo_damda_app/features/expense/presentation/widgets/transfer_row.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

import '../../support/offline_shot.dart';

const _assets = [
  Asset(rowId: 3, assetName: '월급 통장', assetType: 'BANK_ACCOUNT', balance: 100),
  Asset(rowId: 4, assetName: '지갑', assetType: 'CASH', balance: 100),
];

// 이번 달 1일 — 자산 상세는 앞으로의 것을 빼므로 지난 시각이어야 한다. 1일 새벽에도 서게 자산 상세는 지난달 날을 쓴다
String _day(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Expense _tx(int id, String day, String time) => Expense(
  rowId: id,
  expenseType: 'EXPENSE',
  amount: 1000,
  merchant: '거래 $id',
  expenseDate: '${day}T$time',
  assetRowId: 3,
  assetName: '월급 통장',
);

AssetTransfer _tr(int id, String day, String time) => AssetTransfer(
  rowId: id,
  fromAssetRowId: 3,
  fromAssetName: '월급 통장',
  toAssetRowId: 4,
  toAssetName: '지갑',
  amount: 5000,
  description: '이체 $id',
  transferDate: '${day}T$time',
);

/// 화면에 놓인 차례(위에서 아래) — e = 거래, t = 이체.
List<String> _order(WidgetTester tester) {
  final rows = <(double, String)>[
    for (final e in find.byType(ExpenseRow).evaluate())
      (
        tester.getTopLeft(find.byWidget(e.widget)).dy,
        'e${(e.widget as ExpenseRow).expense.rowId}',
      ),
    for (final e in find.byType(TransferRow).evaluate())
      (
        tester.getTopLeft(find.byWidget(e.widget)).dy,
        't${(e.widget as TransferRow).transfer.rowId}',
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final r in rows) r.$2];
}

Future<void> _pump(
  WidgetTester tester,
  Widget home,
  List<Expense> expenses,
  List<AssetTransfer> transfers, {
  double height = 1400,
}) async {
  tester.view.physicalSize = Size(390 * 2, height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: <Override>[
        hideCardProvider.overrideWith((ref, card) => false),
        categoriesProvider.overrideWith((ref) async => const []),
        assetsProvider.overrideWith((ref) async => _assets),
        assetBalanceTrendProvider.overrideWith((ref, key) async => const []),
        assetTransfersProvider.overrideWith((ref, key) async => transfers),
        monthExpensesProvider.overrideWith((ref, key) async => expenses),
        expensesByAssetProvider.overrideWith((ref, key) async => expenses),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: RepaintBoundary(key: offlineShotKey, child: home),
      ),
    ),
  );
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(loadOfflineShotFonts);

  final now = DateTime.now();
  final first = _day(DateTime(now.year, now.month));
  final past = _day(DateTime(now.year, now.month, 0));

  List<Expense> expenses(String d) => [
    _tx(1, d, '21:00:00'),
    _tx(2, d, '12:30:00'),
    _tx(3, d, '12:30:00'),
    _tx(4, d, '08:00:00'),
  ];
  List<AssetTransfer> transfers(String d) => [
    _tr(1, d, '23:10:00'),
    _tr(2, d, '12:30:00'),
    _tr(3, d, '09:15:00'),
  ];
  const want = ['t1', 'e1', 'e2', 'e3', 't2', 't3', 'e4'];

  testWidgets('가계부 — 거래와 이체가 최근 시각부터 섞이고, 같은 시각이면 거래가 먼저다', (tester) async {
    await _pump(
      tester,
      const Scaffold(body: ExpenseScreen()),
      expenses(first),
      transfers(first),
    );
    await offlineShot(tester, 'ledger');
    expect(_order(tester), want);
  });

  testWidgets('자산 상세 최근 거래 — 가계부와 같은 차례', (tester) async {
    await _pump(
      tester,
      const Scaffold(body: AssetDetailScreen(assetId: 3)),
      expenses(past),
      transfers(past),
    );
    await offlineShot(tester, 'asset');
    expect(_order(tester), want);
  });

  testWidgets('같은 시각 거래가 많아도 받은 차례를 지킨다', (tester) async {
    await _pump(
      tester,
      const Scaffold(body: ExpenseScreen()),
      [for (var i = 1; i <= 40; i++) _tx(i, first, '00:00:00')],
      [_tr(1, first, '00:00:00')],
      height: 4200,
    );
    expect(_order(tester), [for (var i = 1; i <= 40; i++) 'e$i', 't1']);
  });
}
