// 자산 상세 최근 거래 — 거래와 이체를 합쳐 최근 12건(디자인시스템 판정 2026-12-31, 웹 relatedItems 와 같다). 이체를 따로 다
// 붙이지 않는다. 제목 옆의 수는 보이는 줄 수다. 연결계좌형 체크카드의 "이번 달 내역" 은 이번 달을 모두 보인다.
//
// 그림: `OFFLINE_SHOT_OUT=<폴더> OFFLINE_SHOT_TAG=<before|after>`.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/presentation/widgets/expense_row.dart';
import 'package:groo_damda_app/features/expense/presentation/widgets/transfer_row.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';

import '../../support/offline_shot.dart';
import '../../support/plain_text.dart';

const _account = Asset(
  rowId: 3,
  assetName: '숲빛은행 입출금',
  assetType: 'BANK_ACCOUNT',
  balance: 1250000,
);
const _checkCard = Asset(
  rowId: 3,
  assetName: '숲빛 체크카드',
  assetType: 'CHECK_CARD',
  paymentAssetRowId: 4,
  monthlyUsedAmount: 90000,
);
const _savings = Asset(rowId: 4, assetName: '비상금', assetType: 'BANK_ACCOUNT');

String _two(int n) => n.toString().padLeft(2, '0');

/// [month]("2026-11") 의 거래 — 날마다 낮 12시.
List<Expense> _expenses(String month, int n) => [
  for (var d = n; d >= 1; d--)
    Expense(
      rowId: 100 + d,
      categoryRowId: 1,
      categoryName: '식비',
      assetRowId: 3,
      expenseType: 'EXPENSE',
      amount: 1000 * d,
      merchant: '가게 $d',
      expenseDate: '$month-${_two(d)}T12:00:00',
    ),
];

/// 같은 달의 이체 — 날마다 아침 9시(같은 날 거래보다 앞선 시각).
List<AssetTransfer> _transfers(String month, int n) => [
  for (var d = 1; d <= n; d++)
    AssetTransfer(
      rowId: d,
      fromAssetRowId: 3,
      fromAssetName: '숲빛은행 입출금',
      toAssetRowId: 4,
      toAssetName: '비상금',
      amount: 10000 * d,
      transferDate: '$month-${_two(d)}T09:00:00',
    ),
];

Future<void> _open(
  WidgetTester tester,
  Asset asset,
  List<Expense> expenses,
  List<AssetTransfer> transfers,
) async {
  tester.view.physicalSize = const Size(390 * 2, 3000 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        assetsProvider.overrideWith((ref) async => [asset, _savings]),
        hideCardProvider.overrideWith((ref, c) => false),
        assetBalanceTrendProvider.overrideWith((ref, key) async => const []),
        assetTransfersProvider.overrideWith((ref, key) async => transfers),
        expensesByAssetProvider.overrideWith(
          (ref, key) async => expenses.take(key.limit).toList(),
        ),
        assetPeriodExpensesProvider.overrideWith((ref, key) async => expenses),
      ],
      child: RepaintBoundary(
        key: offlineShotKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
          home: const Scaffold(body: AssetDetailScreen(assetId: 3)),
        ),
      ),
    ),
  );
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

String _title(WidgetTester tester, String name) => tester
    .widgetList<PListHeader>(find.byType(PListHeader))
    .map((h) => plainOf(h.title))
    .firstWhere((t) => t.startsWith(name));

/// 보이는 줄 — 위에서부터 거래 "e<번호>" · 이체 "t<번호>".
List<String> _rows(WidgetTester tester) => [
  for (final w in tester.widgetList(
    find.byWidgetPredicate((w) => w is ExpenseRow || w is TransferRow),
  ))
    w is ExpenseRow
        ? 'e${w.expense.rowId - 100}'
        : 't${(w as TransferRow).transfer.rowId}',
];

void main() {
  setUpAll(loadOfflineShotFonts);

  testWidgets('이체가 많은 계좌 — 거래와 이체를 합쳐 최근 12건, 제목의 수도 12', (tester) async {
    await _open(
      tester,
      _account,
      _expenses('2026-11', 5),
      _transfers('2026-11', 20),
    );
    await offlineShot(tester, 'account');
    expect(_title(tester, '최근 거래'), '최근 거래 · 12');
    expect(_rows(tester), [for (var d = 20; d >= 9; d--) 't$d']);
  });

  testWidgets('같은 날은 시각 차례로 섞여 잘린다', (tester) async {
    await _open(
      tester,
      _account,
      _expenses('2026-11', 8),
      _transfers('2026-11', 8),
    );
    expect(_title(tester, '최근 거래'), '최근 거래 · 12');
    expect(_rows(tester), [
      for (var d = 8; d >= 3; d--) ...['e$d', 't$d'],
    ]);
  });

  testWidgets('12건이 안 되면 모두 — 제목의 수는 보이는 줄 수', (tester) async {
    await _open(
      tester,
      _account,
      _expenses('2026-11', 3),
      _transfers('2026-11', 4),
    );
    expect(_title(tester, '최근 거래'), '최근 거래 · 7');
    expect(_rows(tester), hasLength(7));
  });

  testWidgets('연결계좌형 체크카드 — 이번 달 내역은 자르지 않는다', (tester) async {
    // 이번 달 1일 0시대 — 언제 돌려도 지나간 이번 달 거래다
    final now = DateTime.now();
    final day = '${now.year}-${_two(now.month)}-01T00:00:00';
    await _open(
      tester,
      _checkCard,
      [for (final e in _expenses('2026-11', 15)) e.copyWith(expenseDate: day)],
      [
        for (var i = 1; i <= 2; i++)
          AssetTransfer(
            rowId: i,
            fromAssetRowId: 3,
            toAssetRowId: 4,
            amount: 10000,
            transferDate: day,
          ),
      ],
    );
    expect(_title(tester, '이번 달 내역'), '이번 달 내역 · 17');
    expect(_rows(tester), hasLength(17));
  });
}
