// 매매 · 거래 취소 뒤 자산 상세의 잔액 추이를 다시 받는다 — 빌드 3125 QA.
//
// 수동 보유 1,234.5주(평가 700,000 · 원가 600,000)를 다 팔고 그 매도를 취소하자 줄 · 머리 평가는 600,000 인데
// 상세 추이 끝값만 매매 전 700,000 에 남았다. 서버 추이는 600,000 이었다(dev 자산 313 집계로 확인) — 앱이
// 매매 뒤 비우는 묶음에 `assetBalanceTrendProvider` 가 없어, 상세를 열 때 받은 값을 계속 그린 것이다.
// 추이는 autoDispose 가 아니라 상세를 닫았다 열어도 그대로다.
//
// 세 길을 잠근다 — 매매 시트의 [저장], 거래 기록 상세의 [거래 취소], 자산 추가 · 편집 저장(잔액 · 평가를 고치면
// 그 시각에 앵커가 찍혀 추이 끝값이 바뀐다).
//
// 매매 뒤 비우는 범위는 웹과 같다 — 웹은 매매를 "ledger" 로 보고 가계부 · 홈 · 통계까지 비운다. 매도의 실현손익이
// 가계부 거래로 잡히므로, 홈 · 가계부가 읽는 월 거래 목록(`monthExpensesProvider`)에 바로 보여야 한다.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/sync/keep_alive_refresh.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_trade.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';

import '../../support/plain_text.dart';
import '../../support/trade_form_sheet.dart';

const _invest = Asset(
  rowId: 313,
  assetName: 'QA3125app',
  assetType: 'INVESTMENT',
  balance: 700000,
  isIncludedInTotal: 'Y',
);

const _holding = AssetHolding(
  rowId: 88,
  linked: false,
  holdingName: 'APPLE INC',
  quantity: '1234.5',
);

const _sell = AssetTrade(
  rowId: 73,
  assetRowId: 313,
  tradeType: 'SELL',
  holdingType: 'STOCK',
  holdingKey: 'APPLE INC',
  quantity: '1234.5',
  amount: 800000,
  fee: 0,
  realizedPl: 200000,
  tradeDate: '2026-12-03T21:43:00',
);

/// 서버 대역 — 매매 · 취소가 성공하면 [onWrite] 로 서버 추이 값을 바꾼다.
class _Repo extends AssetRepository {
  _Repo(this.onWrite) : super(Dio());
  final void Function() onWrite;

  @override
  Future<AssetTrade> createTrade({
    required int assetRowId,
    required String tradeType,
    required String holdingType,
    required String holdingKey,
    required bool linked,
    required String quantity,
    required int amount,
    int? fee,
    String? tradeDate,
    String? description,
    int? settlementAssetRowId,
    TradeFxSettlement? fx,
    bool silent = false,
  }) async {
    onWrite();
    return _sell;
  }

  @override
  Future<void> deleteTrade(int id, {bool silent = false}) async => onWrite();

  @override
  Future<AssetTradePreview> previewTrade({
    required int assetRowId,
    required String tradeType,
    required String holdingType,
    required String holdingKey,
    required bool linked,
    required String quantity,
    required int amount,
    int? fee,
    String? tradeDate,
    int? settlementAssetRowId,
    TradeFxSettlement? fx,
  }) async => const AssetTradePreview(cashDelta: 800000, cashAfter: 800000);

  @override
  Future<List<AssetTrade>> getTrades(int assetRowId) async => const [];
}

/// 상세 화면처럼 추이를 watch 하고 끝값을 글로 그린다.
class _TrendEnd extends ConsumerWidget {
  const _TrendEnd();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final points = ref
        .watch(assetBalanceTrendProvider((assetId: _invest.rowId, weeks: 12)))
        .value;
    if (points == null || points.isEmpty) return const SizedBox.shrink();
    return Text('end=${points.last.krwOrBalance}');
  }
}

/// 홈 · 가계부가 읽는 이번 달 거래 목록 — 내용을 글로 그린다.
MonthKey _thisMonth() {
  final n = DateTime.now();
  return (year: n.year, month: n.month);
}

class _MonthList extends ConsumerWidget {
  const _MonthList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(monthExpensesProvider(_thisMonth())).value;
    if (list == null) return const SizedBox.shrink();
    return Text('month=${list.map((e) => e.description).join(',')}');
  }
}

Widget _host({
  required AssetRepository repo,
  required int Function() serverEnd,
  required void Function(BuildContext) open,
  List<Expense> Function()? serverMonth,
}) => ProviderScope(
  retry: (_, _) => null,
  overrides: [
    assetsProvider.overrideWith((ref) async => [_invest]),
    assetRepositoryProvider.overrideWith((ref) async => repo),
    assetBalanceTrendProvider.overrideWith(
      (ref, key) async => [
        AssetBalancePoint(
          weekStart: '2026-11-30',
          balance: serverEnd(),
          balanceInKrw: serverEnd(),
        ),
      ],
    ),
    if (serverMonth != null)
      monthExpensesProvider.overrideWith((ref, key) async => serverMonth()),
  ],
  child: MaterialApp(
    theme: GrooTheme.light(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('ko'),
    home: Scaffold(
      body: Builder(
        builder: (ctx) => Column(
          children: [
            const _TrendEnd(),
            if (serverMonth != null) const _MonthList(),
            TextButton(onPressed: () => open(ctx), child: const Text('open')),
          ],
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('매매 저장 뒤 상세 추이 끝값을 다시 받는다', (tester) async {
    final l = await AppLocalizations.delegate.load(const Locale('ko'));
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var serverEnd = 700000;
    await tester.pumpWidget(
      _host(
        repo: _Repo(() => serverEnd = 0),
        serverEnd: () => serverEnd,
        open: (ctx) =>
            showTradeFormSheet(ctx, asset: _invest, holding: _holding),
      ),
    );
    await tester.pumpAndSettle();
    expect(findText('end=700000'), findsOneWidget);

    await tester.tap(findText('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '1');
    await tester.enterText(find.byType(TextField).at(1), '1000');
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    await tester.tap(
      find
          .ancestor(
            of: findText(l.tradeRecordBuy),
            matching: find.byType(PButton),
          )
          .last,
    );
    await tester.pumpAndSettle();

    expect(
      findText('end=0'),
      findsOneWidget,
      reason: '매매 뒤 assetBalanceTrendProvider 를 비우지 않았다 — 상세 추이가 매매 전 값에 머문다',
    );
  });

  testWidgets('거래 취소 뒤 상세 추이 끝값을 다시 받는다(700,000 → 600,000)', (tester) async {
    final l = await AppLocalizations.delegate.load(const Locale('ko'));
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 상세를 연 때 받은 값 — 매도 전 평가 700,000. 취소 뒤 서버는 원가 600,000 이다.
    var serverEnd = 700000;
    await tester.pumpWidget(
      _host(
        repo: _Repo(() => serverEnd = 600000),
        serverEnd: () => serverEnd,
        open: (ctx) => showTradeDetailSheet(
          ctx,
          trade: _sell,
          holdingName: 'APPLE INC',
          masked: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(findText('end=700000'), findsOneWidget);

    await tester.tap(findText('open'));
    await tester.pumpAndSettle();
    await tester.tap(findText('거래 취소'));
    await tester.pumpAndSettle();
    // 확인창의 [거래 취소] — 제목과 같은 글이라 버튼으로 고른다.
    await tester.tap(
      find
          .ancestor(
            of: findText(l.tradeDeleteTitle),
            matching: find.byType(PButton),
          )
          .last,
    );
    await tester.pumpAndSettle();

    expect(
      findText('end=600000'),
      findsOneWidget,
      reason:
          '취소 뒤 assetBalanceTrendProvider 를 비우지 않았다 — 상세 추이가 700,000 에 머문다(QA 3125)',
    );
  });

  testWidgets('자산 편집 저장 묶음도 상세 추이를 다시 받는다', (tester) async {
    var serverEnd = 700000;
    await tester.pumpWidget(
      _host(
        repo: _Repo(() {}),
        serverEnd: () => serverEnd,
        // 계좌 · 카드 · 투자 추가 · 편집 폼이 저장 뒤 부르는 묶음
        open: (ctx) =>
            invalidateAfterAssetChangeIn(ProviderScope.containerOf(ctx)),
      ),
    );
    await tester.pumpAndSettle();
    expect(findText('end=700000'), findsOneWidget);

    serverEnd = 800000; // 평가를 800,000 으로 고쳐 저장했다
    await tester.tap(findText('open'));
    await tester.pumpAndSettle();

    expect(
      findText('end=800000'),
      findsOneWidget,
      reason: '자산 변경 묶음에 assetBalanceTrendProvider 가 없다 — 머리 금액만 새 값이다',
    );
  });

  testWidgets('매도 뒤 실현손익 거래가 홈 · 가계부 월 목록에 바로 보인다(웹 ledger 범위)', (
    tester,
  ) async {
    final l = await AppLocalizations.delegate.load(const Locale('ko'));
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 서버의 이번 달 거래 — 매도가 저장되면 실현손익 수입이 한 줄 생긴다.
    var month = <Expense>[
      const Expense(
        rowId: 1,
        expenseType: 'EXPENSE',
        amount: 12000,
        description: 'lunch',
      ),
    ];
    await tester.pumpWidget(
      _host(
        repo: _Repo(
          () => month = [
            ...month,
            const Expense(
              rowId: 2,
              assetRowId: 313,
              expenseType: 'INCOME',
              amount: 200000,
              description: 'realized',
            ),
          ],
        ),
        serverEnd: () => 0,
        serverMonth: () => month,
        open: (ctx) =>
            showTradeFormSheet(ctx, asset: _invest, holding: _holding),
      ),
    );
    await tester.pumpAndSettle();
    expect(findText('month=lunch'), findsOneWidget);

    await tester.tap(findText('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '1');
    await tester.enterText(find.byType(TextField).at(1), '1000');
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    await tester.tap(
      find
          .ancestor(
            of: findText(l.tradeRecordBuy),
            matching: find.byType(PButton),
          )
          .last,
    );
    await tester.pumpAndSettle();

    expect(
      findText('month=lunch,realized'),
      findsOneWidget,
      reason: '매매 뒤 monthExpensesProvider 를 비우지 않았다 — 실현손익이 홈 · 가계부에 안 보인다',
    );
  });
}
