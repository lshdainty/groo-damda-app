// 외화 예수금(2-C) + 매수 · 매도 달러 결제 — 2026-12-03 사용자 결정.
//
// - 증권 계좌의 달러는 보유와 따로 "달러 예수금" 한 줄이다(통화 + 금액 + 환율, 원화 평가 = 금액 × 환율). API 도 `holdings`
//   와 따로 `fxCash` 키로 오간다. 투자 편집이 그 칸의 주인이라 수정 때 늘 싣는다(`[]` = 전부 지움).
// - 매수 · 매도 시트에 결제 · 받을 곳 "달러 예수금" — 달러 금액 · 수수료 · 환율을 보내고 원화는 서버가 정해 미리보기로 준다.
// - 숫자 칸은 JSON 숫자로 온다(금액 8자리 · 환율 6자리). 요청은 문자열로 보낸다 — double 을 거치지 않는다.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/patch.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_krw.dart';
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
import 'package:groo_damda_app/shared/ds/input/p_input.dart';

import '../../support/plain_text.dart';
import '../../support/trade_form_sheet.dart';

/// 서버가 실제로 내리는 꼴 — 따옴표 없는 숫자, 금액 8자리 · 환율 6자리(FxCashApiControllerTest).
const _assetJson = '''
{
  "rowId": 20, "assetName": "연금 증권", "assetType": "INVESTMENT", "currency": "KRW",
  "balance": 2710483, "cashBalance": 300000, "holdingBalance": 2410483,
  "holdings": [{"rowId": 3, "holdingType": "STOCK", "linked": true, "tossSymbol": "AAPL", "quantity": 10.00000000,
                "holdingValue": 700000}],
  "fxCash": [{"rowId": 50, "currency": "USD", "amount": 1234.56000000, "exchangeRate": 1385.500000,
              "krwValue": 1710483, "sortOrder": 0}],
  "fxCashBalance": 1710483
}
''';

final Asset _invest = Asset.fromJson(
  jsonDecode(_assetJson) as Map<String, dynamic>,
).copyWith(isIncludedInTotal: 'Y', institution: '키움증권');

const _apple = AssetHolding(
  rowId: 3,
  linked: true,
  tossSymbol: 'AAPL',
  nameKr: '애플',
  nameEn: 'Apple',
  quantity: '10',
  holdingValue: 700000,
);

const _previewJson = {
  'soldCost': 0,
  'realizedPl': null,
  'cashDelta': 0,
  'cashAfter': 300000,
  'fundingAmount': 0,
  'cashCurrency': 'KRW',
  'fundingCurrency': null,
  'fxCurrency': 'USD',
  'fxBefore': 50.00,
  'fxDelta': -1235.79,
  'fxAfter': -1185.79,
  'amountKrw': 1710483,
  'feeKrw': 1704,
  'fxLineCreated': false,
};

/// 경로별 요청 본문을 잡고, 미리보기 · 매매 · 자산 응답을 서버 꼴로 돌려준다.
class _Adapter implements HttpClientAdapter {
  final bodies = <String, Map<String, dynamic>>{};
  Map<String, dynamic> preview = Map.of(_previewJson);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final d = options.data;
    if (d is Map) bodies[options.path] = Map<String, dynamic>.from(d);
    final Object data = switch (options.path) {
      '/asset-trade/preview' => preview,
      '/asset-trade' => {
        'rowId': 1,
        'assetRowId': 20,
        'tradeType': 'BUY',
        'holdingKey': 'AAPL',
        'quantity': 10,
        'amount': 1710483,
        'fee': 1704,
        'settlementCurrency': 'USD',
        'fxAmount': 1234.56000000,
        'fxFee': 1.23000000,
        'fxRate': 1385.500000,
      },
      '/asset-trades' => const <Object>[],
      _ => jsonDecode(_assetJson),
    };
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'code': 'OK', 'message': '', 'data': data}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void _useLocale(String code) {
  final saved = Intl.defaultLocale;
  addTearDown(() => Intl.defaultLocale = saved);
  Intl.defaultLocale = code;
}

Future<_Adapter> _pump(
  WidgetTester tester, {
  required Asset asset,
  required void Function(BuildContext ctx) open,
  List<Override> extra = const [],
  String locale = 'ko',
}) async {
  _useLocale(locale);
  final adapter = _Adapter();
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        assetsProvider.overrideWith((ref) async => [asset]),
        assetRepositoryProvider.overrideWith(
          (ref) async => AssetRepository(Dio()..httpClientAdapter = adapter),
        ),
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
  return adapter;
}

Finder _inputIn(Key key) =>
    find.descendant(of: find.byKey(key), matching: find.byType(EditableText));

Finder _button(String label) =>
    find.ancestor(of: findText(label), matching: find.byType(PButton)).last;

void main() {
  group('도메인 — 서버 숫자를 문자열로', () {
    test('자산 응답 fxCash · fxCashBalance', () {
      final f = _invest.fxCash.single;
      expect(f.rowId, 50);
      expect(f.currency, 'USD');
      expect(f.amount, '1234.56');
      expect(f.exchangeRate, '1385.5');
      expect(f.krwValue, 1710483);
      expect(_invest.fxCashBalance, 1710483);
      // holdings 에는 외화 줄이 없다
      expect(_invest.holdings.single.tossSymbol, 'AAPL');
      // 옛 서버 — 칸이 없으면 빈 목록 · 0
      final old = Asset.fromJson(const {
        'rowId': 1,
        'assetName': 'x',
        'assetType': 'INVESTMENT',
      });
      expect(old.fxCash, isEmpty);
      expect(old.fxCashBalance, 0);
    });

    test('매매 · 미리보기 응답의 외화 칸', () {
      final t = AssetTrade.fromJson(const {
        'rowId': 1,
        'assetRowId': 20,
        'tradeType': 'BUY',
        'holdingKey': 'AAPL',
        'settlementCurrency': 'USD',
        'fxAmount': 1234.56000000,
        'fxFee': 1.23000000,
        'fxRate': 1385.500000,
      });
      expect(t.settlementCurrency, 'USD');
      expect(t.fxAmount, '1234.56');
      expect(t.fxFee, '1.23');
      expect(t.fxRate, '1385.5');
      final p = AssetTradePreview.fromJson(_previewJson);
      expect(p.fxCurrency, 'USD');
      expect(p.fxBefore, '50');
      expect(p.fxDelta, '-1235.79');
      expect(p.fxAfter, '-1185.79');
      expect(p.amountKrw, 1710483);
      expect(p.feeKrw, 1704);
      expect(p.fxLineCreated, isFalse);
      expect(p.cashDelta, 0);
    });

    test('라이브 평가는 주식 몫만 — 달러 예수금 몫을 합계에서 빼먹지 않는다', () {
      final live = withLiveHolding(_invest, 800000);
      expect(live.holdingBalance, 800000 + 1710483);
      expect(live.balanceInKrw, 300000 + 800000 + 1710483);
      expect(securitiesValueOf(live), 800000);
      expect(securitiesValueOf(_invest), 700000);
    });
  });

  group('저장소 — 요청 본문', () {
    late _Adapter adapter;
    late AssetRepository repo;
    setUp(() {
      adapter = _Adapter();
      repo = AssetRepository(Dio()..httpClientAdapter = adapter);
    });

    test('생성 — fxCash 는 문자열, sortOrder · krwValue 는 싣지 않는다', () async {
      await repo.create(
        assetName: '증권',
        assetType: 'INVESTMENT',
        fxCash: const [
          FxCashLine(
            currency: 'USD',
            amount: '-10.5',
            exchangeRate: '1300',
            krwValue: 1,
            sortOrder: 3,
          ),
        ],
      );
      expect(adapter.bodies['/asset']!['fxCash'], [
        {'currency': 'USD', 'amount': '-10.5', 'exchangeRate': '1300'},
      ]);
    });

    test('생성 — 안 넘기면 키가 없다', () async {
      await repo.create(assetName: '증권', assetType: 'INVESTMENT');
      expect(adapter.bodies['/asset']!.containsKey('fxCash'), isFalse);
    });

    test('수정 — keep 이면 키가 없고(그대로), [] 면 빈 배열(전부 삭제), 줄은 rowId 와 함께', () async {
      await repo.update(id: 20, assetName: '증권', assetType: 'INVESTMENT');
      expect(adapter.bodies['/asset/20']!.containsKey('fxCash'), isFalse);

      await repo.update(
        id: 20,
        assetName: '증권',
        assetType: 'INVESTMENT',
        fxCash: const Patch.set([]),
      );
      expect(adapter.bodies['/asset/20']!['fxCash'], isEmpty);

      await repo.update(
        id: 20,
        assetName: '증권',
        assetType: 'INVESTMENT',
        fxCash: Patch.set(_invest.fxCash),
      );
      expect(adapter.bodies['/asset/20']!['fxCash'], [
        {
          'rowId': 50,
          'currency': 'USD',
          'amount': '1234.56',
          'exchangeRate': '1385.5',
        },
      ]);
    });

    test('매매 달러 결제 — 외화 칸은 문자열, 원화 amount · fee 는 싣지 않는다', () async {
      const fx = TradeFxSettlement(
        currency: 'USD',
        amount: '1234.56',
        fee: '1.23',
        rate: '1385.5',
      );
      await repo.createTrade(
        assetRowId: 20,
        tradeType: 'BUY',
        holdingType: 'STOCK',
        holdingKey: 'AAPL',
        linked: true,
        quantity: '10',
        amount: 0,
        fx: fx,
      );
      await repo.previewTrade(
        assetRowId: 20,
        tradeType: 'BUY',
        holdingType: 'STOCK',
        holdingKey: 'AAPL',
        linked: true,
        quantity: '10',
        amount: 0,
        fx: fx,
      );
      for (final path in ['/asset-trade', '/asset-trade/preview']) {
        final b = adapter.bodies[path]!;
        expect(b['settlementCurrency'], 'USD', reason: path);
        expect(b['fxAmount'], '1234.56', reason: path);
        expect(b['fxFee'], '1.23', reason: path);
        expect(b['fxRate'], '1385.5', reason: path);
        expect(b.containsKey('amount'), isFalse, reason: path);
        expect(b.containsKey('fee'), isFalse, reason: path);
        expect(b['settlementAssetRowId'], isNull, reason: path);
      }
    });

    test('매매 달러 결제 — 환율 · 수수료를 비우면 키를 뺀다(서버가 줄의 환율 · 0)', () async {
      await repo.createTrade(
        assetRowId: 20,
        tradeType: 'SELL',
        holdingType: 'STOCK',
        holdingKey: 'AAPL',
        linked: true,
        quantity: '1',
        amount: 0,
        fx: const TradeFxSettlement(currency: 'USD', amount: '10'),
      );
      final b = adapter.bodies['/asset-trade']!;
      expect(b['fxAmount'], '10');
      expect(b.containsKey('fxFee'), isFalse);
      expect(b.containsKey('fxRate'), isFalse);
    });

    test('원화 결제는 그대로 — 외화 칸이 없다', () async {
      await repo.createTrade(
        assetRowId: 20,
        tradeType: 'BUY',
        holdingType: 'STOCK',
        holdingKey: '005930',
        linked: true,
        quantity: '1',
        amount: 70000,
      );
      final b = adapter.bodies['/asset-trade']!;
      expect(b['amount'], 70000);
      expect(b['fee'], 0);
      expect(b.containsKey('settlementCurrency'), isFalse);
      expect(b.containsKey('fxAmount'), isFalse);
    });
  });

  group('투자 편집 — 달러 예수금 섹션', () {
    testWidgets('기존 줄을 그대로 열고 저장하면 fxCash 를 rowId 와 문자열로 싣는다', (tester) async {
      final adapter = await _pump(
        tester,
        asset: _invest,
        open: (ctx) => showInvestmentEditDialog(ctx, _invest),
      );
      expect(findText('달러 예수금'), findsOneWidget);
      expect(findText(r'$ USD'), findsOneWidget);
      expect(findText('약 1,710,483원'), findsOneWidget);
      // USD 줄이 이미 있으니 추가 단추가 없다(통화당 한 줄)
      expect(findText('달러 예수금 추가'), findsNothing);

      await tester.tap(_button('저장'));
      await tester.pumpAndSettle();
      expect(adapter.bodies['/asset/20']!['fxCash'], [
        {
          'rowId': 50,
          'currency': 'USD',
          'amount': '1234.56',
          'exchangeRate': '1385.5',
        },
      ]);
    });

    testWidgets('줄을 지우고 저장하면 빈 배열 — 전부 삭제', (tester) async {
      final adapter = await _pump(
        tester,
        asset: _invest,
        open: (ctx) => showInvestmentEditDialog(ctx, _invest),
      );
      await tester.tap(find.bySemanticsLabel(RegExp('달러 예수금')).last);
      await tester.pumpAndSettle();
      expect(findText(r'$ USD'), findsNothing);
      expect(findText('달러 예수금 추가'), findsOneWidget);
      await tester.tap(_button('저장'));
      await tester.pumpAndSettle();
      expect(adapter.bodies['/asset/20']!['fxCash'], isEmpty);
    });

    testWidgets('추가 → 음수 금액 · 환율 입력 → 약 원화 → 저장 본문', (tester) async {
      final plain = _invest.copyWith(fxCash: const [], fxCashBalance: 0);
      final adapter = await _pump(
        tester,
        asset: plain,
        open: (ctx) => showInvestmentEditDialog(ctx, plain),
      );
      await tester.tap(_button('달러 예수금 추가'));
      await tester.pumpAndSettle();
      expect(findText('금액 (\$)'), findsOneWidget);

      // 환율을 비운 채 저장하면 칸 오류로 막는다(서버 AST_040)
      await tester.tap(_button('저장'));
      await tester.pumpAndSettle();
      expect(findText('환율을 입력해주세요.'), findsOneWidget);
      expect(adapter.bodies.containsKey('/asset/20'), isFalse);

      final fields = find.descendant(
        of: find.byKey(const ValueKey('fx-cash-section')),
        matching: find.byType(EditableText),
      );
      // 붙여 넣은 "-1234.555" — 부호는 앞 부호 단추로 옮기고 칸에는 절댓값만(input.md 음수를 받는 금액)
      await tester.enterText(fields.at(0), '-1234.555');
      await tester.enterText(fields.at(1), '1300');
      await tester.pumpAndSettle();
      // 센트까지만 남고 천 단위 쉼표(input.md 숫자 · 금액)
      expect(
        tester.widget<EditableText>(fields.at(0)).controller.text,
        '1,234.55',
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('fx-cash-section')),
          matching: find.text('\u2212'),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<EditableText>(fields.at(1)).controller.text,
        '1,300',
      );
      expect(findText('약 −1,604,915원'), findsOneWidget);

      await tester.tap(_button('저장'));
      await tester.pumpAndSettle();
      // 요청에는 쉼표가 없다
      expect(adapter.bodies['/asset/20']!['fxCash'], [
        {'currency': 'USD', 'amount': '-1234.55', 'exchangeRate': '1300'},
      ]);
    });

    testWidgets('외화 계좌면 추가 단추가 없다 — 원화 투자 자산 전용', (tester) async {
      final usd = _invest.copyWith(
        currency: 'USD',
        exchangeRate: 1400,
        fxCash: const [],
      );
      await _pump(
        tester,
        asset: usd,
        open: (ctx) => showInvestmentEditDialog(ctx, usd),
      );
      expect(findText('달러 예수금 추가'), findsNothing);
    });
  });

  group('자산 상세 — 달러 예수금 줄', () {
    final detailOverrides = <Override>[
      assetBalanceTrendProvider.overrideWith(
        (ref, key) async => const <AssetBalancePoint>[],
      ),
      assetTradesProvider.overrideWith(
        (ref, id) async => const [
          AssetTrade(
            rowId: 1,
            assetRowId: 20,
            tradeType: 'BUY',
            linked: true,
            holdingKey: 'AAPL',
            nameKr: '애플',
            quantity: '10',
            amount: 1710483,
            fee: 1704,
            tradeDate: '2026-10-19T09:30:00',
            settlementCurrency: 'USD',
            fxAmount: '1234.56',
            fxFee: '1.23',
            fxRate: '1385.5',
          ),
        ],
      ),
      assetTransfersProvider.overrideWith(
        (ref, key) async => const <AssetTransfer>[],
      ),
      expensesByAssetProvider.overrideWith((ref, key) async => const []),
      assetPeriodExpensesProvider.overrideWith((ref, key) async => const []),
    ];

    testWidgets('달러 금액 + 약 원화 · 환율, 평가금액은 주식 몫만 · 거래 기록에 \$', (tester) async {
      await _pump(
        tester,
        asset: _invest,
        extra: detailOverrides,
        open: (ctx) => showAssetDetailRich(ctx, _invest),
      );
      expect(find.byKey(const ValueKey('fx-cash-USD')), findsOneWidget);
      expect(findText(r'$1,234.56'), findsOneWidget);
      expect(findText('약 1,710,483원 · 환율 1,385.5'), findsOneWidget);
      // 평가금액 = 보유 평가 − 달러 예수금 몫
      expect(findText('700,000원'), findsWidgets);
      expect(findText('2,410,483원'), findsNothing);
      // 거래 기록 줄 설명에 달러 금액
      expect(findTextContaining(r'10월 19일 · $1,234.56'), findsOneWidget);

      // 거래 상세 — 외화 거래대금(아래 환율) · 외화 수수료
      await tester.tap(findText('매수 · AAPL 10주'));
      await tester.pumpAndSettle();
      expect(findText('외화 거래대금'), findsOneWidget);
      expect(findText(r'$1.23'), findsOneWidget);
      expect(findText('환율 1,385.5'), findsOneWidget);
      // 무엇으로 결제했는지 — 웹 TradeDetailSurface "결제: 달러 예수금"
      expect(findText('결제'), findsOneWidget);
      expect(
        find.descendant(
          of: find.ancestor(of: findText('결제'), matching: find.byType(KvRow)),
          matching: findText('달러 예수금'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('en — 원화는 공용 표기 "₩1,000" 하나(뒤에 붙인 "0₩" 이 없다)', (tester) async {
      await _pump(
        tester,
        asset: _invest,
        extra: detailOverrides,
        locale: 'en',
        open: (ctx) => showAssetDetailRich(ctx, _invest),
      );
      // 원화 예수금 · 평가금액 · 거래 기록 줄
      expect(findText('₩300,000'), findsOneWidget);
      expect(findText('₩700,000'), findsWidgets);
      expect(findTextContaining('₩1,710,483'), findsWidgets);
      expect(
        find.byWidgetPredicate(
          (w) => w is RichText && RegExp(r'\d₩').hasMatch(w.text.toPlainText()),
        ),
        findsNothing,
        reason: '숫자 뒤에 ₩ 를 붙인 글이 남았다',
      );

      // 거래 상세 — 거래대금 · 수수료 · 결제
      await tester.tap(findTextContaining('Buy · AAPL'));
      await tester.pumpAndSettle();
      expect(findText('Paid with'), findsOneWidget);
      expect(findText('USD cash'), findsWidgets);
      expect(findText('₩1,704'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is RichText && RegExp(r'\d₩').hasMatch(w.text.toPlainText()),
        ),
        findsNothing,
      );
    });
  });

  group('매매 시트 — 달러 예수금 결제', () {
    Future<_Adapter> openTrade(
      WidgetTester tester, {
      String locale = 'ko',
      String type = 'BUY',
    }) => _pump(
      tester,
      asset: _invest,
      locale: locale,
      open: (ctx) => showTradeFormSheet(
        ctx,
        asset: _invest,
        holding: _apple,
        defaultType: type,
      ),
    );

    // 결제 계좌 · 받을 곳은 ds Select(상자 폼) — 그 라벨의 칸을 눌러 목록을 연다
    Future<void> pickFx(WidgetTester tester, String row, String fx) async {
      expect(findText(row), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('trade-settlement')));
      await tester.pumpAndSettle();
      await tester.tap(findText(fx).last);
      await tester.pumpAndSettle();
    }

    testWidgets('ko — 달러 금액 · 수수료 · 환율(줄의 환율로 채움) → 미리보기 → 저장 본문', (
      tester,
    ) async {
      final adapter = await openTrade(tester);
      await pickFx(tester, '결제 계좌', '달러 예수금');
      expect(findText('거래대금 (\$)'), findsOneWidget);
      expect(findText('수수료 · 세금 (\$)'), findsOneWidget);
      expect(findText('환율'), findsOneWidget);
      // 처음 값이 줄의 환율이라 그렇게 알린다(웹 trade.fxRateHelp 와 같은 글)
      expect(findText('USD 1당 원화예요. 처음 값은 달러 예수금의 환율이에요.'), findsOneWidget);
      // 원화 칸은 사라진다
      expect(findText('거래대금 (원)'), findsNothing);
      expect(
        tester
            .widget<EditableText>(_inputIn(const ValueKey('trade-fx-rate')))
            .controller
            .text,
        '1,385.5',
        reason: '줄의 환율을 천 단위 쉼표로 채운다',
      );

      await tester.enterText(find.byType(EditableText).first, '1234.5');
      await tester.enterText(
        _inputIn(const ValueKey('trade-fx-amount')),
        '1234.56',
      );
      await tester.enterText(_inputIn(const ValueKey('trade-fx-fee')), '1.23');
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).first)
            .controller
            .text,
        '1,234.5',
        reason: '수량도 쓰는 동안 쉼표',
      );
      // 칸에는 쓰는 동안 쉼표 — 요청에는 쉼표가 없다(아래 fxAmount '1234.56')
      expect(
        tester
            .widget<EditableText>(_inputIn(const ValueKey('trade-fx-amount')))
            .controller
            .text,
        '1,234.56',
      );

      final asked = adapter.bodies['/asset-trade/preview']!;
      expect(asked['quantity'], '1234.5');
      expect(asked['fxAmount'], '1234.56');
      expect(asked['fxRate'], '1385.5');
      expect(asked.containsKey('amount'), isFalse);

      expect(findText('거래 후 달러 예수금'), findsOneWidget);
      expect(findText('−\$1,185.79'), findsOneWidget);
      expect(findText(r'거래 전 $50.00'), findsOneWidget);
      expect(findText('원화 환산'), findsOneWidget);
      expect(findText('1,710,483원'), findsOneWidget);
      // 원화 거래대금(수수료 뺀 값) 아래 수수료만 — "포함" 을 붙이면 위 숫자가 수수료를 품은 값처럼 읽힌다(QA D1)
      expect(findText('수수료 1,704원'), findsOneWidget);
      expect(findTextContaining('포함'), findsNothing);
      // 마이너스여도 막지 않는다 — 안내만
      expect(findText('달러 예수금이 마이너스가 돼요. 그대로 기록돼요.'), findsOneWidget);

      await tester.tap(_button('매수 기록'));
      await tester.pumpAndSettle();
      final saved = adapter.bodies['/asset-trade']!;
      expect(saved['quantity'], '1234.5');
      expect(saved['settlementCurrency'], 'USD');
      expect(saved['fxAmount'], '1234.56');
      expect(saved['fxFee'], '1.23');
      expect(saved['fxRate'], '1385.5');
      expect(saved.containsKey('amount'), isFalse);
      expect(saved['settlementAssetRowId'], isNull);
    });

    testWidgets('en — same flow, English labels', (tester) async {
      await openTrade(tester, locale: 'en');
      await pickFx(tester, 'Settlement account', 'USD cash');
      expect(findText(r'Trade amount ($)'), findsOneWidget);
      expect(findText('Exchange rate'), findsOneWidget);
      expect(
        findText('KRW per 1 USD. Starts from the USD cash rate.'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(EditableText).first, '10');
      await tester.enterText(
        _inputIn(const ValueKey('trade-fx-amount')),
        '1234.56',
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect(findText('USD cash after trade'), findsOneWidget);
      expect(findText('−\$1,185.79'), findsOneWidget);
      expect(findText(r'Before $50.00'), findsOneWidget);
      expect(findText('In KRW'), findsOneWidget);
      expect(findText('₩1,710,483'), findsOneWidget);
      // 수수료는 원화 거래대금 아래 따로 — "Incl." · "After" 를 붙이지 않는다(QA D1)
      expect(findText('Fee ₩1,704'), findsOneWidget);
    });

    testWidgets('매도 — 받을 곳에서 달러 예수금, 줄이 새로 생기면 안내', (tester) async {
      final adapter = await openTrade(tester, type: 'SELL');
      adapter.preview = {
        ..._previewJson,
        'fxBefore': 0,
        'fxDelta': 100.00,
        'fxAfter': 100.00,
        'fxLineCreated': true,
      };
      expect(findText('결제 계좌'), findsNothing);
      await pickFx(tester, '받을 곳', '달러 예수금');
      expect(findText('매도 대금이 달러 예수금으로 들어가요. 원화 예수금은 그대로예요.'), findsOneWidget);
      await tester.enterText(find.byType(EditableText).first, '1');
      await tester.enterText(
        _inputIn(const ValueKey('trade-fx-amount')),
        '100',
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect(findText(r'$100.00'), findsOneWidget);
      expect(findText('저장하면 달러 예수금 줄이 새로 생겨요.'), findsOneWidget);
      expect(findText('수수료 1,704원'), findsOneWidget);
      expect(findTextContaining('뺌'), findsNothing);
    });

    for (final (locale, row, fx, help) in [
      ('ko', '결제 계좌', '달러 예수금', 'USD 1당 원화예요. 이 거래에 적용한 환율을 넣어주세요.'),
      (
        'en',
        'Settlement account',
        'USD cash',
        'KRW per 1 USD. Enter the rate applied to this trade.',
      ),
    ]) {
      testWidgets('$locale — 달러 예수금 줄이 없으면 환율 칸이 비어 열리고 직접 넣으라고 알린다', (
        tester,
      ) async {
        final noLine = _invest.copyWith(fxCash: const []);
        await _pump(
          tester,
          asset: noLine,
          locale: locale,
          open: (ctx) =>
              showTradeFormSheet(ctx, asset: noLine, holding: _apple),
        );
        await pickFx(tester, row, fx);
        expect(
          tester
              .widget<EditableText>(_inputIn(const ValueKey('trade-fx-rate')))
              .controller
              .text,
          isEmpty,
        );
        expect(findText(help), findsOneWidget);
        // 줄 있음 문장(처음 값은 줄의 환율)은 동작과 맞지 않아 보이지 않는다
        expect(findTextContaining('USD cash rate'), findsNothing);
        expect(findTextContaining('달러 예수금의 환율'), findsNothing);
      });
    }

    testWidgets('환율을 지우고 저장하면 칸 오류 — 요청이 안 나간다', (tester) async {
      final adapter = await openTrade(tester);
      await pickFx(tester, '결제 계좌', '달러 예수금');
      await tester.enterText(find.byType(EditableText).first, '1');
      await tester.enterText(_inputIn(const ValueKey('trade-fx-amount')), '10');
      await tester.enterText(_inputIn(const ValueKey('trade-fx-rate')), '');
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      await tester.tap(_button('매수 기록'));
      await tester.pumpAndSettle();
      expect(findText('환율을 입력해주세요.'), findsOneWidget);
      expect(adapter.bodies.containsKey('/asset-trade'), isFalse);
    });

    testWidgets('외화 계좌 매도 — 받을 곳 줄이 없다(달러 예수금은 원화 투자 자산 전용)', (tester) async {
      final usd = _invest.copyWith(currency: 'USD', exchangeRate: 1400);
      await _pump(
        tester,
        asset: usd,
        open: (ctx) => showTradeFormSheet(
          ctx,
          asset: usd,
          holding: _apple,
          defaultType: 'SELL',
        ),
      );
      expect(findText('받을 곳'), findsNothing);
    });

    testWidgets('달러 칸도 원 칸처럼 단위 꼬리 — 거래대금 · 수수료 칸 뒤에 "\$"(웹과 같다)', (
      tester,
    ) async {
      await openTrade(tester);
      // 원 칸은 "원" 꼬리
      expect(
        find.descendant(of: find.byType(PInput).at(1), matching: findText('원')),
        findsOneWidget,
      );
      await pickFx(tester, '결제 계좌', '달러 예수금');
      for (final key in const ['trade-fx-amount', 'trade-fx-fee']) {
        expect(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: findText(r'$'),
          ),
          findsOneWidget,
          reason: '$key 칸 뒤 단위',
        );
      }
    });

    // groo-design #332 field.md 「칸 순서 — 뒤 칸을 바꾸는 칸이 먼저」 — 바뀌는 칸에 이미 적은 값은 지우지 않는다.
    // 되돌리면 다시 보이고, 숨은 동안에는 요청(_tradeMoneyBody — 미리보기 · 저장)에 싣지 않는다.
    testWidgets('숨은 칸의 값 — 원화 금액을 적고 달러로 바꿨다 되돌리면 다시 보이고, 숨은 쪽은 본문에 없다', (
      tester,
    ) async {
      final adapter = await openTrade(tester);
      final edits = find.byType(EditableText);
      await tester.enterText(edits.at(0), '10');
      await tester.enterText(edits.at(1), '120000');
      await tester.enterText(edits.at(2), '300');
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect(adapter.bodies['/asset-trade/preview']!['amount'], 120000);

      await pickFx(tester, '결제 계좌', '달러 예수금');
      await tester.enterText(
        _inputIn(const ValueKey('trade-fx-amount')),
        '82.76',
      );
      await tester.enterText(_inputIn(const ValueKey('trade-fx-fee')), '0.2');
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      final fxAsked = adapter.bodies['/asset-trade/preview']!;
      expect(fxAsked['fxAmount'], '82.76');
      expect(fxAsked['fxFee'], '0.2');
      expect(fxAsked.containsKey('amount'), isFalse);
      expect(fxAsked.containsKey('fee'), isFalse);

      await pickFx(tester, '결제 계좌', '증권계좌 예수금');
      // 원화 칸이 적어 둔 값 그대로 돌아온다
      expect(findText('120,000'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      final krwAsked = adapter.bodies['/asset-trade/preview']!;
      expect(krwAsked['amount'], 120000);
      expect(krwAsked['fee'], 300);
      for (final k in const [
        'settlementCurrency',
        'fxAmount',
        'fxFee',
        'fxRate',
      ]) {
        expect(krwAsked.containsKey(k), isFalse, reason: k);
      }

      await tester.tap(_button('매수 기록'));
      await tester.pumpAndSettle();
      final saved = adapter.bodies['/asset-trade']!;
      expect(saved['amount'], 120000);
      expect(saved['fee'], 300);
      for (final k in const [
        'settlementCurrency',
        'fxAmount',
        'fxFee',
        'fxRate',
      ]) {
        expect(saved.containsKey(k), isFalse, reason: k);
      }
    });

    testWidgets('숨은 칸의 값 — 달러로 저장하면 적어 둔 원화 amount · fee 를 싣지 않는다', (
      tester,
    ) async {
      final adapter = await openTrade(tester);
      final edits = find.byType(EditableText);
      await tester.enterText(edits.at(0), '10');
      await tester.enterText(edits.at(1), '120000');
      await tester.enterText(edits.at(2), '300');
      await pickFx(tester, '결제 계좌', '달러 예수금');
      await tester.enterText(
        _inputIn(const ValueKey('trade-fx-amount')),
        '82.76',
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      await tester.tap(_button('매수 기록'));
      await tester.pumpAndSettle();
      final saved = adapter.bodies['/asset-trade']!;
      expect(saved['settlementCurrency'], 'USD');
      expect(saved['fxAmount'], '82.76');
      expect(saved.containsKey('amount'), isFalse);
      expect(saved.containsKey('fee'), isFalse);
    });
  });

  group('투자 편집 — 부호 단추(음수를 받는 금액) · 머리 합계', () {
    Finder signIn(Finder within) => find.descendant(
      of: within,
      matching: find.byKey(const ValueKey('input-sign-toggle')),
    );
    String signOf(WidgetTester tester, Finder within) => tester
        .widget<Text>(
          find.descendant(of: signIn(within), matching: find.byType(Text)),
        )
        .data!;
    final cashField = find.byKey(const ValueKey('investment-cash'));
    final fxSection = find.byKey(const ValueKey('fx-cash-section'));

    testWidgets('머리 요약 "N종목 · 합계" 에 달러 예수금의 원화 평가가 든다(웹과 같다)', (tester) async {
      final manual = _invest.copyWith(
        holdings: const [
          AssetHolding(linked: false, holdingName: '비상장', holdingValue: 700000),
        ],
      );
      await _pump(
        tester,
        asset: manual,
        open: (ctx) => showInvestmentEditDialog(ctx, manual),
      );
      // 보유 700,000 + 달러 예수금 round(1234.56 × 1385.5) = 1,710,483
      expect(findText('1종목 · 2,410,483원'), findsOneWidget);
      expect(findText('1종목 · 700,000원'), findsNothing);
    });

    testWidgets('원화 예수금 — 저장된 음수를 열면 − 와 절댓값, 한 글자 고쳐도 부호가 남는다', (
      tester,
    ) async {
      final neg = _invest.copyWith(cashBalance: -500);
      final adapter = await _pump(
        tester,
        asset: neg,
        open: (ctx) => showInvestmentEditDialog(ctx, neg),
      );
      final input = find.descendant(
        of: cashField,
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(input).controller.text, '500');
      expect(signOf(tester, cashField), '\u2212');

      await tester.enterText(input, '600');
      await tester.pumpAndSettle();
      await tester.tap(_button('저장'));
      await tester.pumpAndSettle();
      expect(adapter.bodies['/asset/20']!['cashBalance'], -600);
      expect(adapter.bodies['/asset/20']!.containsKey('isOverdraft'), isFalse);
    });

    testWidgets('원화 예수금 — 부호만 바꿔도 고친 것이다(+ 로 저장), 0 은 부호 없이', (tester) async {
      final neg = _invest.copyWith(cashBalance: -500);
      final adapter = await _pump(
        tester,
        asset: neg,
        open: (ctx) => showInvestmentEditDialog(ctx, neg),
      );
      await tester.tap(signIn(cashField));
      await tester.pumpAndSettle();
      expect(signOf(tester, cashField), '+');
      await tester.tap(_button('저장'));
      await tester.pumpAndSettle();
      expect(adapter.bodies['/asset/20']!['cashBalance'], 500);
    });

    final noHoldings = _invest.copyWith(
      holdings: const [],
      fxCash: const [],
      fxCashBalance: 0,
      cashBalance: null,
      balance: -500,
    );
    Finder cashInput() =>
        find.descendant(of: cashField, matching: find.byType(EditableText));

    testWidgets('원화 예수금 — 보유 없는 자산은 balance 에 부호를 실어 보낸다(붙여 넣은 "-1234")', (
      tester,
    ) async {
      final plain = noHoldings.copyWith(balance: 1000);
      final adapter = await _pump(
        tester,
        asset: plain,
        open: (ctx) => showInvestmentEditDialog(ctx, plain),
      );
      expect(signOf(tester, cashField), '+');
      // 부호는 단추로, 칸에는 숫자만
      await tester.enterText(cashInput(), '-1234');
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(cashInput()).controller.text, '1,234');
      expect(signOf(tester, cashField), '\u2212');
      await tester.tap(_button('저장'));
      await tester.pumpAndSettle();
      expect(adapter.bodies['/asset/20']!['balance'], -1234);
      // isOverdraft 를 싣지 않는다 — 서버는 빚 아닌 종류에 false 가 오면 양수로 강제한다(AssetSignPolicy). 키가 없으면 보낸 부호 그대로
      expect(adapter.bodies['/asset/20']!.containsKey('isOverdraft'), isFalse);
    });

    testWidgets('원화 예수금 — 0 이면 부호는 그대로 두고 저장은 부호 없는 0', (tester) async {
      final adapter = await _pump(
        tester,
        asset: noHoldings,
        open: (ctx) => showInvestmentEditDialog(ctx, noHoldings),
      );
      expect(signOf(tester, cashField), '\u2212');
      await tester.enterText(cashInput(), '0');
      await tester.pumpAndSettle();
      expect(signOf(tester, cashField), '\u2212');
      await tester.tap(_button('저장'));
      await tester.pumpAndSettle();
      expect(adapter.bodies['/asset/20']!['balance'], 0);
    });

    final fxNeg = _invest.copyWith(
      fxCash: const [
        FxCashLine(
          rowId: 50,
          currency: 'USD',
          amount: '-50',
          exchangeRate: '1385.5',
        ),
      ],
    );
    Finder fxAmount() => find
        .descendant(of: fxSection, matching: find.byType(EditableText))
        .first;

    testWidgets('달러 예수금 — 저장된 음수 줄을 고쳐도 부호가 남는다(빼기 없는 자판)', (tester) async {
      final adapter = await _pump(
        tester,
        asset: fxNeg,
        open: (ctx) => showInvestmentEditDialog(ctx, fxNeg),
      );
      expect(tester.widget<EditableText>(fxAmount()).controller.text, '50');
      expect(signOf(tester, fxSection), '\u2212');
      // iOS 숫자 · 소수 자판엔 빼기가 없다 — 부호는 단추가 든다
      expect(
        tester.widget<EditableText>(fxAmount()).keyboardType,
        const TextInputType.numberWithOptions(decimal: true),
      );

      await tester.enterText(fxAmount(), '60.5');
      await tester.pumpAndSettle();
      expect(findText('약 −83,823원'), findsOneWidget);
      await tester.tap(_button('저장'));
      await tester.pumpAndSettle();
      expect(adapter.bodies['/asset/20']!['fxCash'], [
        {
          'rowId': 50,
          'currency': 'USD',
          'amount': '-60.5',
          'exchangeRate': '1385.5',
        },
      ]);
    });

    testWidgets('달러 예수금 — 단추로 부호만 바꾸면 양수로 저장', (tester) async {
      final adapter = await _pump(
        tester,
        asset: fxNeg,
        open: (ctx) => showInvestmentEditDialog(ctx, fxNeg),
      );
      await tester.tap(signIn(fxSection));
      await tester.pumpAndSettle();
      expect(signOf(tester, fxSection), '+');
      expect(findText('약 69,275원'), findsOneWidget);
      await tester.tap(_button('저장'));
      await tester.pumpAndSettle();
      expect(
        (adapter.bodies['/asset/20']!['fxCash'] as List).single['amount'],
        '50',
      );
    });
  });
}
