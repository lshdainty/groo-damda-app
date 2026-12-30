// 2026-12-03 사용자 결정 두 건.
//
// 1-A) 종목 이름 — 서버가 보유마다 마스터 이름(nameKr · nameEn)을 내린다. 자산 상세 보유 줄 · 거래 기록 줄 · 거래 상세 ·
//      투자 편집 보유 줄 · 매수 · 매도 시트가 모두 이름(앱 언어 순서)을 보이고, 이름이 코드와 다르면 보조 줄에 코드를 둔다.
//      예전엔 연동 종목의 holdingName 이 비어(서버가 null) 코드 "005930" 만 보였다.
// 2-A) 예수금 — 보유가 있어도 예수금 칸을 보이고 그 아래 평가금액 합계(읽기 전용)를 둔다. 저장은 `cashBalance` 로만
//      싣는다(옛 `balance` 와 같이 싣지 않는다 — 두 번 세지 않게).
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_trade.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_form_sheet.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/stocks/application/live_prices.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/features/subscription/data/subscription_repository.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';

import '../../support/plain_text.dart';
import '../../support/trade_form_sheet.dart';
import '../../support/pin_format_now.dart';

const _samsung = AssetHolding(
  rowId: 3,
  linked: true,
  tossSymbol: '005930',
  nameKr: '삼성전자',
  nameEn: 'Samsung Electronics',
  quantity: '10',
  holdingValue: 700000,
);

const _invest = Asset(
  rowId: 20,
  assetName: '연금 증권',
  assetType: 'INVESTMENT',
  balance: 1000000,
  cashBalance: 300000,
  holdingBalance: 700000,
  institution: '키움증권',
  isIncludedInTotal: 'Y',
  holdings: [_samsung],
);

const _trade = AssetTrade(
  rowId: 1,
  assetRowId: 20,
  tradeType: 'BUY',
  linked: true,
  holdingKey: '005930',
  quantity: '10',
  amount: 700000,
  tradeDate: '2026-10-19T09:30:00',
);

/// 나가는 요청 본문을 그대로 잡는다 — 키를 실었는지까지 본다.
class _BodyAdapter implements HttpClientAdapter {
  Map<String, dynamic>? body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final d = options.data;
    if (d is Map) body = Map<String, dynamic>.from(d);
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'code': 'OK',
        'message': '',
        'data': {'rowId': 20, 'assetName': 'x', 'assetType': 'INVESTMENT'},
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// 앱 언어 — 화면 글(Localizations)과 이름 고르기(Intl.defaultLocale, 앱이 `syncIntlLocale` 로 맞춘다)를 같이 정한다.
void _useLocale(String code) {
  final saved = Intl.defaultLocale;
  addTearDown(() => Intl.defaultLocale = saved);
  Intl.defaultLocale = code;
}

Future<void> _pump(
  WidgetTester tester, {
  required Asset asset,
  required void Function(BuildContext ctx) open,
  List<Override> extra = const [],
  String locale = 'ko',
}) async {
  _useLocale(locale);
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        assetsProvider.overrideWith((ref) async => [asset]),
        // 시세 게이트를 꺼 둔다 — 연동 줄은 시세 없이 "시세 연동 대기" 로 그린다
        myFeaturesProvider.overrideWith(
          (ref) async => const MyFeatures(features: [], connectedBrokers: []),
        ),
        livePricesProvider.overrideWith(
          (ref, key) async => const LivePrices.empty(),
        ),
        ...extra,
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(locale),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => open(ctx),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
}

List<Override> get _detailOverrides => [
  assetBalanceTrendProvider.overrideWith(
    (ref, key) async => const <AssetBalancePoint>[],
  ),
  assetTradesProvider.overrideWith((ref, id) async => [_trade]),
  assetTransfersProvider.overrideWith(
    (ref, key) async => const <AssetTransfer>[],
  ),
  expensesByAssetProvider.overrideWith((ref, key) async => const []),
  assetPeriodExpensesProvider.overrideWith((ref, key) async => const []),
];

Finder _cashInput() => find.descendant(
  of: find.byKey(const ValueKey('investment-cash')),
  matching: find.byType(EditableText),
);

void main() {
  pinFormatNow(DateTime(2026, 12, 15));
  group('1-A 종목 이름', () {
    test('거래 기록 이름 — 보유에 없으면(다 팔았으면) 거래 응답의 마스터 이름, 없으면 코드', () {
      _useLocale('ko');
      const sold = AssetTrade(
        rowId: 2,
        assetRowId: 20,
        tradeType: 'SELL',
        linked: true,
        holdingKey: 'AAPL',
        nameKr: '애플',
        nameEn: 'Apple',
      );
      expect(tradeHoldingName(sold, const []), '애플');
      expect(tradeHoldingCode(sold, const []), 'AAPL');
      expect(tradeHoldingName(_trade, const [_samsung]), '삼성전자');
      const bare = AssetTrade(
        rowId: 3,
        assetRowId: 20,
        tradeType: 'BUY',
        linked: true,
        holdingKey: 'SPY',
      );
      expect(tradeHoldingName(bare, const []), 'SPY');
      expect(tradeHoldingCode(bare, const []), isNull);
      Intl.defaultLocale = 'en';
      expect(tradeHoldingName(sold, const []), 'Apple');
    });

    testWidgets('자산 상세 — 보유 줄 · 거래 기록 줄 · 거래 상세가 이름을 보이고 보조 줄에 코드', (
      tester,
    ) async {
      await _pump(
        tester,
        asset: _invest,
        extra: _detailOverrides,
        open: (ctx) => showAssetDetailRich(ctx, _invest),
      );
      // 보유 줄 — 제목은 이름, 설명 앞에 코드
      expect(findText('삼성전자'), findsOneWidget);
      expect(findTextContaining('005930 · 10주'), findsOneWidget);
      // 거래 기록 줄 — 코드가 아니라 이름, 설명 앞에 코드
      expect(findText('매수 · 삼성전자 10주'), findsOneWidget);
      expect(findText('005930 · 10월 19일'), findsOneWidget);
      expect(findText('매수 · 005930 10주'), findsNothing);

      // 거래 상세 — 종목 값은 이름, 그 아래 작은 글이 코드
      await tester.tap(findText('매수 · 삼성전자 10주'));
      await tester.pumpAndSettle();
      expect(findText('005930'), findsOneWidget);
      expect(findText('삼성전자'), findsNWidgets(2));
    });

    testWidgets('영어 앱 — nameEn 을 먼저 고른다', (tester) async {
      await _pump(
        tester,
        asset: _invest,
        extra: _detailOverrides,
        locale: 'en',
        open: (ctx) => showAssetDetailRich(ctx, _invest),
      );
      expect(findText('Samsung Electronics'), findsOneWidget);
      expect(findTextContaining('Samsung Electronics 10'), findsOneWidget);
      expect(findText('삼성전자'), findsNothing);
    });

    testWidgets('투자 편집 보유 줄 — 이름 + 보조 줄 코드', (tester) async {
      await _pump(
        tester,
        asset: _invest,
        open: (ctx) => showInvestmentEditDialog(ctx, _invest),
      );
      expect(findText('삼성전자'), findsOneWidget);
      expect(findText('005930 · 연동'), findsOneWidget);
    });

    testWidgets('매수 · 매도 시트 — 종목 줄이 이름 + 보조 줄 코드', (tester) async {
      await _pump(
        tester,
        asset: _invest,
        open: (ctx) =>
            showTradeFormSheet(ctx, asset: _invest, holding: _samsung),
      );
      expect(findText('삼성전자'), findsOneWidget);
      expect(findTextContaining('005930 · 보유 10'), findsOneWidget);
    });

    // 평단가는 원화 — 앱의 원화 표기(ko "545원" · en "₩545")로 단위를 붙인다(QA 3123: "평단가 545")
    for (final (locale, want) in [
      ('ko', '보유 1,234.5 · 평단가 545원'),
      // en 수량은 단위까지(holdingQtyWithUnit) — ko 는 수만
      ('en', 'Holding 1,234.5 shares · Avg. ₩545'),
    ]) {
      testWidgets('매수 · 매도 시트 머리 — 평단가에 원화 단위($locale)', (tester) async {
        const holding = AssetHolding(
          rowId: 4,
          linked: true,
          tossSymbol: 'AAPL',
          nameKr: '애플',
          nameEn: 'Apple',
          quantity: '1234.5',
          holdingValue: 700000,
          avgPrice: '545.2',
        );
        await _pump(
          tester,
          asset: _invest,
          locale: locale,
          open: (ctx) =>
              showTradeFormSheet(ctx, asset: _invest, holding: holding),
        );
        expect(findTextContaining(want), findsOneWidget);
      });
    }

    // 보유 수량 단위(QA 실측 2026-12-15 "Holding 1") — en 은 holdingQtyWithUnit 와 같은 꼴: 주식 "1 share" · "20 shares",
    // 코인 "1 unit" · "0.5 units", 금 g. ko 는 그대로 "보유 1"(수만). 웹 AssetTradeDialog.heldSummary.i18n.test.tsx 와 같은 값.
    for (final (locale, qty, type, want) in [
      ('en', '1', AssetHoldingType.stock, 'Holding 1 share · Avg. '),
      ('en', '20', AssetHoldingType.stock, 'Holding 20 shares · Avg. '),
      ('en', '1', AssetHoldingType.crypto, 'Holding 1 unit · Avg. '),
      ('en', '0.5', AssetHoldingType.crypto, 'Holding 0.5 units · Avg. '),
      ('ko', '1', AssetHoldingType.stock, '보유 1 · 평단가 '),
      ('ko', '0.5', AssetHoldingType.crypto, '보유 0.5 · 평단가 '),
    ]) {
      testWidgets('매수 · 매도 시트 머리 — 보유 $qty ${type.name}($locale)', (
        tester,
      ) async {
        final holding = AssetHolding(
          rowId: 5,
          holdingType: type,
          holdingName: 'Sample',
          quantity: qty,
          holdingValue: 10000,
          avgPrice: '1000',
        );
        await _pump(
          tester,
          asset: _invest,
          locale: locale,
          open: (ctx) =>
              showTradeFormSheet(ctx, asset: _invest, holding: holding),
        );
        expect(findTextContaining(want), findsOneWidget);
      });
    }

    testWidgets('매수 · 매도 시트 머리 — 금은 3.75 g(en)', (tester) async {
      const holding = AssetHolding(
        rowId: 6,
        holdingType: AssetHoldingType.gold,
        holdingName: 'Gold bar',
        quantity: '3.75',
        holdingValue: 500000,
        avgPrice: '1000',
      );
      await _pump(
        tester,
        asset: _invest,
        locale: 'en',
        open: (ctx) =>
            showTradeFormSheet(ctx, asset: _invest, holding: holding),
      );
      // 금은 g 를 숫자와 띄운다(#713, U+00A0 — findTextContaining 은 보통 띄어쓰기로 견준다)
      expect(findTextContaining('Holding 3.75 g · Avg. '), findsOneWidget);
    });
  });

  group('2-A 보유가 있어도 예수금', () {
    Future<_BodyAdapter> openEdit(WidgetTester tester, Asset asset) async {
      final adapter = _BodyAdapter();
      await _pump(
        tester,
        asset: asset,
        extra: [
          assetRepositoryProvider.overrideWith(
            (ref) async => AssetRepository(Dio()..httpClientAdapter = adapter),
          ),
        ],
        open: (ctx) => showInvestmentEditDialog(ctx, asset),
      );
      return adapter;
    }

    Future<void> save(WidgetTester tester) async {
      await tester.tap(
        find.ancestor(of: findText('저장'), matching: find.byType(PButton)).last,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('예수금 칸(서버 cashBalance) + 그 아래 평가금액 합계(읽기 전용)', (tester) async {
      await openEdit(tester, _invest);
      expect(findText('예수금'), findsOneWidget);
      expect(
        tester.widget<EditableText>(_cashInput()).controller.text,
        '300,000',
      );
      expect(findText('보유 종목 평가금액과 따로 세요. 매수 · 매도하면 바뀌어요.'), findsOneWidget);
      expect(findText('평가금액 합계'), findsOneWidget);
      expect(find.byKey(const ValueKey('holdings-total')), findsOneWidget);
      // 합계는 예수금 칸 아래
      expect(
        tester.getTopLeft(findText('평가금액 합계')).dy,
        greaterThan(tester.getTopLeft(findText('예수금')).dy),
      );
    });

    testWidgets('예수금을 고쳐 저장하면 cashBalance 로만 — balance 는 싣지 않는다', (
      tester,
    ) async {
      final adapter = await openEdit(tester, _invest);
      await tester.enterText(_cashInput(), '450000');
      await tester.pumpAndSettle();
      await save(tester);
      final body = adapter.body!;
      expect(body['cashBalance'], 450000);
      expect(body.containsKey('balance'), isFalse);
      expect((body['holdings'] as List).single['tossSymbol'], '005930');
    });

    testWidgets('예수금을 안 고쳤으면 cashBalance 키가 없다 — 그 사이 매매로 움직인 예수금을 되돌리지 않는다', (
      tester,
    ) async {
      final adapter = await openEdit(tester, _invest);
      await save(tester);
      final body = adapter.body!;
      expect(body.containsKey('cashBalance'), isFalse);
      expect(body.containsKey('balance'), isFalse);
    });

    testWidgets('보유가 없으면 예전처럼 balance(= 예수금)만', (tester) async {
      const noHoldings = Asset(
        rowId: 20,
        assetName: '연금 증권',
        assetType: 'INVESTMENT',
        balance: 300000,
        cashBalance: 300000,
        institution: '키움증권',
        isIncludedInTotal: 'Y',
      );
      final adapter = await openEdit(tester, noHoldings);
      expect(findText('평가금액 합계'), findsNothing);
      await tester.enterText(_cashInput(), '450000');
      await tester.pumpAndSettle();
      await save(tester);
      final body = adapter.body!;
      expect(body['balance'], 450000);
      expect(body.containsKey('cashBalance'), isFalse);
    });
  });
}
