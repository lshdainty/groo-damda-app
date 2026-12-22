// 금현물 연동(4c) — 금 추가는 KRX 금시장 두 상품(금 99.99_1Kg · 미니금 99.99_100g) 중 하나를 고르면 연동 줄(g 당 시세 × g),
// "직접 입력" 이면 종전 수동 금 줄이다. 연동 금 줄은 주식 연동 줄과 같은 길(시세 요청 · 평가 합계 · 상세 줄)로 평가된다.
//
// 저장은 실제 서버를 부르지 않는다 — 요청 본문만 잡는다(dev 와 운영이 같은 나무 키라 금 연동 저장을 손으로 시험하지 않는다).
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_trade.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_form_sheet.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/stocks/application/securities_providers.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';
import 'package:groo_damda_app/features/stocks/data/securities_repository.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/features/stocks/data/stocks_repository.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/features/subscription/data/subscription_repository.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';

import '../../support/plain_text.dart';

const _gold1kg = StockMasterItem(
  countryCode: 'KR',
  marketCode: 'KRX_GOLD',
  symbol: 'M04020000',
  nameKr: '금 99.99_1Kg',
  nameEn: 'Gold 99.99_1Kg',
  securityType: 'COMMODITY',
  currency: 'KRW',
);

const _goldMini = StockMasterItem(
  countryCode: 'KR',
  marketCode: 'KRX_GOLD',
  symbol: 'M04020100',
  nameKr: '미니금 99.99_100g',
  nameEn: 'Mini Gold 99.99_100g',
  securityType: 'COMMODITY',
  currency: 'KRW',
);

const _namu = MyFeatures(
  features: ['SECURITIES'],
  connectedBrokers: ['NAMU'],
  primaryBroker: 'NAMU',
);

const _tossOnly = MyFeatures(
  features: ['SECURITIES'],
  connectedBrokers: ['TOSS'],
  primaryBroker: 'TOSS',
);

/// 시세 저장소 대역 — 금은 g 당 원화(152,340원), 삼성전자는 70,000원. 받은 심볼을 적어 둔다.
class _Prices extends SecuritiesRepository {
  _Prices() : super(Dio());

  final asked = <List<String>>[];

  @override
  Future<List<SecuritiesQuote>> getPrices(
    List<String> symbols, {
    SecuritiesBroker? broker,
  }) async {
    asked.add(symbols);
    return [
      if (symbols.contains('M04020000'))
        const SecuritiesQuote(
          symbol: 'M04020000',
          price: 152340,
          currency: 'KRW',
          previousClose: 151000,
          marketCode: 'KRX_GOLD',
        ),
      if (symbols.contains('005930'))
        const SecuritiesQuote(
          symbol: '005930',
          price: 70000,
          currency: 'KRW',
          previousClose: 69000,
        ),
    ];
  }

  @override
  Future<double?> getExchangeRate({
    String base = 'USD',
    String quote = 'KRW',
    SecuritiesBroker? broker,
  }) async => null;
}

/// 나가는 요청을 그대로 잡는다(경로 · 쿼리 · 본문) — 응답은 [respond] 가 정한다.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);

  final Object? Function(RequestOptions o) respond;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'code': 'OK',
        'message': '',
        'data': respond(options),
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

Map<String, dynamic> _json(StockMasterItem s) => {
  'countryCode': s.countryCode,
  'marketCode': s.marketCode,
  'symbol': s.symbol,
  'nameKr': s.nameKr,
  'nameEn': s.nameEn,
  'securityType': s.securityType,
  'currency': s.currency,
};

const _emptyInvest = Asset(
  rowId: 31,
  assetName: '금 통장',
  assetType: 'INVESTMENT',
  balance: 0,
  isIncludedInTotal: 'Y',
);

Widget _form({
  required _Adapter save,
  required MyFeatures features,
  required _Prices prices,
  Future<List<StockMasterItem>> Function()? products,
}) => ProviderScope(
  retry: (_, _) => null,
  overrides: [
    assetsProvider.overrideWith((ref) async => const [_emptyInvest]),
    myFeaturesProvider.overrideWith((ref) async => features),
    assetRepositoryProvider.overrideWith(
      (ref) async => AssetRepository(Dio()..httpClientAdapter = save),
    ),
    securitiesRepositoryProvider.overrideWith((ref) async => prices),
    goldProductsProvider.overrideWith(
      (ref) => (products ?? () async => const [_gold1kg, _goldMini])(),
    ),
  ],
  child: MaterialApp(
    theme: GrooTheme.light(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('ko'),
    home: Scaffold(
      body: Builder(
        builder: (ctx) => TextButton(
          onPressed: () => showInvestmentEditDialog(ctx, _emptyInvest),
          child: const Text('open'),
        ),
      ),
    ),
  ),
);

Future<void> _openForm(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
}

Future<void> _tapAddGold(WidgetTester tester) async {
  await tester.tap(findText('금 추가').first);
  await tester.pumpAndSettle();
}

Map<String, dynamic> _savedHolding(_Adapter save) {
  final body = save.requests.last.data as Map;
  return ((body['holdings'] as List).single as Map).cast<String, dynamic>();
}

void main() {
  group('상품 목록 API', () {
    test('KRX_GOLD 시장으로 두 상품만 받는다 — 검색어 없이, 종목코드 순(1Kg → 100g)', () async {
      final adapter = _Adapter(
        (_) => {
          'content': [_json(_goldMini), _json(_gold1kg)],
        },
      );
      final repo = StocksRepository(Dio()..httpClientAdapter = adapter);

      final items = await repo.goldProducts();

      final q = adapter.requests.single;
      expect(q.path, '/stocks');
      expect(q.queryParameters['marketCode'], 'KRX_GOLD');
      expect(q.queryParameters.containsKey('keyword'), isFalse);
      expect(items.map((s) => s.symbol), ['M04020000', 'M04020100']);
      expect(items.first.nameEn, 'Gold 99.99_1Kg');
    });
  });

  group('저장 본문', () {
    test(
      '연동 금 줄 — GOLD · linked · KRX_GOLD · 종목코드 · g 수량(문자열)만, 이름 · 평가액은 싣지 않는다',
      () async {
        final save = _Adapter(
          (_) => {'rowId': 1, 'assetName': 'x', 'assetType': 'INVESTMENT'},
        );
        await AssetRepository(Dio()..httpClientAdapter = save).create(
          assetName: '금 통장',
          assetType: 'INVESTMENT',
          holdings: const [
            AssetHolding(
              holdingType: AssetHoldingType.gold,
              linked: true,
              marketCode: 'KRX_GOLD',
              tossSymbol: 'M04020000',
              quantity: '3.75',
              nameKr: '금 99.99_1Kg',
              nameEn: 'Gold 99.99_1Kg',
            ),
          ],
        );
        expect(_savedHolding(save), {
          'holdingType': 'GOLD',
          'linked': true,
          'marketCode': 'KRX_GOLD',
          'tossSymbol': 'M04020000',
          'quantity': '3.75',
        });
      },
    );

    test('수동 금 줄 — 종목코드 · 시장을 싣지 않는다(서버 400)', () async {
      final save = _Adapter(
        (_) => {'rowId': 1, 'assetName': 'x', 'assetType': 'INVESTMENT'},
      );
      await AssetRepository(Dio()..httpClientAdapter = save).create(
        assetName: '금 통장',
        assetType: 'INVESTMENT',
        holdings: const [
          AssetHolding(
            holdingType: AssetHoldingType.gold,
            holdingName: '금반지',
            holdingValue: 300000,
          ),
        ],
      );
      final h = _savedHolding(save);
      expect(h['holdingType'], 'GOLD');
      expect(h['linked'], isFalse);
      expect(h.containsKey('tossSymbol'), isFalse);
      expect(h.containsKey('marketCode'), isFalse);
    });
  });

  group('평가 — 연동 금 줄도 주식 연동 줄과 같은 길', () {
    const goldAsset = Asset(
      rowId: 7,
      assetName: '금 통장',
      assetType: 'INVESTMENT',
      balance: 1,
      holdings: [
        AssetHolding(
          holdingType: AssetHoldingType.gold,
          linked: true,
          marketCode: 'KRX_GOLD',
          tossSymbol: 'M04020000',
          quantity: '3.75',
        ),
        AssetHolding(linked: true, tossSymbol: '005930', quantity: '2'),
        AssetHolding(
          holdingType: AssetHoldingType.gold,
          holdingName: '금반지',
          holdingValue: 100000,
        ),
      ],
    );

    test('시세 요청 목록에 금 종목코드가 든다', () {
      expect(valuationSymbolsOf(const [goldAsset]), {'M04020000', '005930'});
    });

    testWidgets('평가액 = g 당 시세 × g + 주식 + 수동, 등락은 전일 종가로', (tester) async {
      final prices = _Prices();
      final container = ProviderContainer(
        overrides: [
          myFeaturesProvider.overrideWith((ref) async => _namu),
          assetsProvider.overrideWith((ref) async => const [goldAsset]),
          securitiesRepositoryProvider.overrideWith((ref) async => prices),
        ],
      );
      addTearDown(container.dispose);
      container.listen(investmentValuationMapProvider, (_, _) {});
      await tester.pump(const Duration(milliseconds: 100));

      expect(prices.asked.single.toSet(), {'M04020000', '005930'});
      final v = container.read(investmentValuationMapProvider).value![7]!;
      // 152,340 × 3.75 = 571,275 · 70,000 × 2 = 140,000 · 수동 100,000
      expect(v.value, 571275 + 140000 + 100000);
      // (152,340 − 151,000) × 3.75 = 5,025 · (70,000 − 69,000) × 2 = 2,000
      expect(v.changeAmt, 5025 + 2000);
    });

    testWidgets('금 시세만 못 받으면(나무 미연결 — 서버가 금만 뺀다) 그 자산은 서버 잔액으로 남는다', (
      tester,
    ) async {
      final prices = _PricesWithoutGold();
      final container = ProviderContainer(
        overrides: [
          myFeaturesProvider.overrideWith((ref) async => _tossOnly),
          assetsProvider.overrideWith((ref) async => const [goldAsset]),
          securitiesRepositoryProvider.overrideWith((ref) async => prices),
        ],
      );
      addTearDown(container.dispose);
      container.listen(investmentValuationMapProvider, (_, _) {});
      await tester.pump(const Duration(milliseconds: 100));

      expect(container.read(investmentValuationMapProvider).value, isEmpty);
    });
  });

  group('금 추가 시트', () {
    testWidgets('상품 둘 + 직접 입력 — 상품을 고르면 연동 금 줄, g 수량을 고쳐 저장하면 연동 본문', (
      tester,
    ) async {
      final save = _Adapter(
        (_) => {'rowId': 31, 'assetName': 'x', 'assetType': 'INVESTMENT'},
      );
      final prices = _Prices();
      await _openForm(
        tester,
        _form(save: save, features: _namu, prices: prices),
      );

      await _tapAddGold(tester);
      expect(findText('금 99.99_1Kg'), findsOneWidget);
      expect(findText('미니금 99.99_100g'), findsOneWidget);
      expect(findText('직접 입력'), findsOneWidget);
      expect(findText('시세 × 수량(g)으로 평가해요'), findsNWidgets(2));

      await tester.tap(findText('금 99.99_1Kg'));
      await tester.pumpAndSettle();

      // 보유 칸 — 금 섹션 · 연동 배지 · g 단위 · 시세 × 수량(1g)
      expect(findText('연동'), findsWidgets);
      expect(prices.asked.last, ['M04020000']);
      final qty = find.byWidgetPredicate(
        (w) => w is EditableText && w.controller.text == '1',
      );
      expect(qty, findsOneWidget);
      await tester.enterText(qty, '3.75');
      await tester.pumpAndSettle();
      // 152,340 × 3.75 = 571,275
      expect(
        find.byWidgetPredicate(
          (w) => w is EditableText && w.controller.text == '571,275',
        ),
        findsWidgets,
      );

      // 같은 상품은 다시 고를 수 없다(이미 담은 연동 줄)
      await _tapAddGold(tester);
      expect(
        find.byKey(const ValueKey('gold-product-M04020000')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('gold-product-M04020100')),
        findsOneWidget,
      );
      await tester.tap(find.bySemanticsLabel('닫기').last);
      await tester.pumpAndSettle();

      await tester.tap(findText('저장').last);
      await tester.pumpAndSettle();
      final h = _savedHolding(save);
      expect(h['holdingType'], 'GOLD');
      expect(h['linked'], isTrue);
      expect(h['marketCode'], 'KRX_GOLD');
      expect(h['tossSymbol'], 'M04020000');
      expect(h['quantity'], '3.75');
      expect(h.containsKey('holdingName'), isFalse);
      expect(h.containsKey('holdingValue'), isFalse);
    });

    testWidgets('직접 입력 — 종전 수동 금 줄(이름 · 평가액 칸)', (tester) async {
      final save = _Adapter(
        (_) => {'rowId': 31, 'assetName': 'x', 'assetType': 'INVESTMENT'},
      );
      await _openForm(
        tester,
        _form(save: save, features: _namu, prices: _Prices()),
      );
      await _tapAddGold(tester);
      await tester.tap(findText('직접 입력'));
      await tester.pumpAndSettle();

      // 이름 칸이 열린다 — 금 이름을 적고 저장하면 수동 금 줄
      await tester.enterText(
        find
            .byWidgetPredicate(
              (w) => w is EditableText && w.controller.text.isEmpty,
            )
            .first,
        '금반지',
      );
      await tester.pumpAndSettle();
      await tester.tap(findText('저장').last);
      await tester.pumpAndSettle();
      final h = _savedHolding(save);
      expect(h['holdingType'], 'GOLD');
      expect(h['linked'], isFalse);
      expect(h['holdingName'], '금반지');
      expect(h.containsKey('tossSymbol'), isFalse);
    });

    testWidgets('금 시세 연결이 없으면(토스만) 고른 상품은 이름만 든 수동 금 줄 — 코드를 싣지 않는다', (
      tester,
    ) async {
      final save = _Adapter(
        (_) => {'rowId': 31, 'assetName': 'x', 'assetType': 'INVESTMENT'},
      );
      await _openForm(
        tester,
        _form(save: save, features: _tossOnly, prices: _Prices()),
      );
      await _tapAddGold(tester);
      expect(findText('금 시세 연결이 없어 평가액을 직접 입력해요'), findsNWidgets(2));
      await tester.tap(findText('미니금 99.99_100g'));
      await tester.pumpAndSettle();

      await tester.tap(findText('저장').last);
      await tester.pumpAndSettle();
      final h = _savedHolding(save);
      expect(h['holdingType'], 'GOLD');
      expect(h['linked'], isFalse);
      expect(h['holdingName'], '미니금 99.99_100g');
      expect(h.containsKey('tossSymbol'), isFalse);
      expect(h.containsKey('marketCode'), isFalse);
    });

    testWidgets('상품을 못 받으면 실패 + 다시 시도, 직접 입력 줄은 남는다', (tester) async {
      var fail = true;
      var calls = 0;
      await _openForm(
        tester,
        _form(
          save: _Adapter((_) => null),
          features: _namu,
          prices: _Prices(),
          products: () async {
            calls++;
            if (fail) throw StateError('서버 원문');
            return const [_gold1kg, _goldMini];
          },
        ),
      );
      await _tapAddGold(tester);
      expect(
        find.byKey(const ValueKey('gold-products-failure')),
        findsOneWidget,
      );
      expect(findText('금 상품을 불러오지 못했어요'), findsOneWidget);
      expect(findTextContaining('서버 원문'), findsNothing);
      expect(findText('직접 입력'), findsOneWidget);

      fail = false;
      final before = calls;
      await tester.tap(findText('다시 시도'));
      await tester.pumpAndSettle();
      expect(calls, greaterThan(before));
      expect(findText('금 99.99_1Kg'), findsOneWidget);
    });
  });

  testWidgets('상세의 연동 금 줄 — g 수량 · g 당 시세 · 평가액(시세 × g), 누르면 종목 상세가 아니라 보유 상세', (
    tester,
  ) async {
    const asset = Asset(
      rowId: 9,
      assetName: '금 통장',
      assetType: 'INVESTMENT',
      balance: 1,
      holdings: [
        AssetHolding(
          holdingType: AssetHoldingType.gold,
          linked: true,
          marketCode: 'KRX_GOLD',
          tossSymbol: 'M04020000',
          quantity: '3.75',
          nameKr: '금 99.99_1Kg',
          nameEn: 'Gold 99.99_1Kg',
        ),
      ],
    );
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          myFeaturesProvider.overrideWith((ref) async => _namu),
          assetsProvider.overrideWith((ref) async => const [asset]),
          securitiesRepositoryProvider.overrideWith((ref) async => _Prices()),
          assetBalanceTrendProvider.overrideWith(
            (ref, key) async => const <AssetBalancePoint>[],
          ),
          assetTradesProvider.overrideWith(
            (ref, id) async => const <AssetTrade>[],
          ),
          assetTransfersProvider.overrideWith(
            (ref, key) async => const <AssetTransfer>[],
          ),
          expensesByAssetProvider.overrideWith((ref, key) async => const []),
          assetPeriodExpensesProvider.overrideWith(
            (ref, key) async => const [],
          ),
        ],
        child: MaterialApp(
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => showAssetDetailRich(ctx, asset),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(findText('open'));
    await tester.pumpAndSettle();

    expect(findText('금 99.99_1Kg'), findsOneWidget);
    // 주식 줄과 같은 짜임 — "{수량} · 현재가 {값} 연동", 금은 g 당 값이라 "현재가 g당"(웹 asset:holdings.linkedGoldSub 와 같은 글)
    expect(findTextContaining('3.75g · 현재가 g당 152,340원 연동'), findsOneWidget);
    expect(findTextContaining('3.75주'), findsNothing);
    expect(findText('571,275원'), findsWidgets);
    // 금은 시세만 지원한다(상세 · 호가 · 캔들 409) — 줄은 종목 상세로 가는 링크 줄이 아니다. 누르면 보유 상세 시트(#328)가
    // 뜨고, 그 머리는 종목 이름 · 줄의 메타 줄이다
    final name = findText('금 99.99_1Kg');
    expect(
      find.ancestor(of: name, matching: find.byType(PListLinkItem)),
      findsNothing,
    );
    await tester.tap(
      find.ancestor(of: name, matching: find.byType(PListButtonItem)),
    );
    await tester.pumpAndSettle();
    expect(findText('금 99.99_1Kg'), findsNWidgets(2));
    expect(findTextContaining('3.75g · 현재가 g당 152,340원 연동'), findsNWidgets(2));
  });
}

/// 금은 빼고 주식만 돌려준다 — 나무가 연결되지 않은 사용자에게 서버가 섞인 요청에서 금만 빼는 모양.
class _PricesWithoutGold extends _Prices {
  @override
  Future<List<SecuritiesQuote>> getPrices(
    List<String> symbols, {
    SecuritiesBroker? broker,
  }) async => [
    for (final q in await super.getPrices(symbols, broker: broker))
      if (q.symbol != 'M04020000') q,
  ];
}
