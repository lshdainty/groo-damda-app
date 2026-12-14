// 보유 종목코드 · 별칭(D) + 투자 편집 평가금액 합계 칸(QA D1 · C) — back #462 계약.
//
// D) 이름 순서: 별칭 → 앱 언어별 마스터 이름(ko: nameKr→nameEn, en: nameEn→nameKr) → holdingName(매매는 holdingKey) → 코드.
//    비구독자가 종목 검색으로 고른 수동 줄도 marketCode · tossSymbol 을 싣고(주식), 그 줄의 이름을 고치면 holdingName 이 아니라
//    holdingAlias 로 간다(holdingName 은 매매 짝 키). 별칭은 Patch — null(키 없음) 유지 · "" 해제 · 값 설정.
// D1) 평가금액 합계 칸이 처음 값에 굳었다(PInput initialValue) — 값이 바뀌면 칸도 바뀐다.
// C) 시세를 모르는 연동 줄이 있으면 합계 칸은 수동 합이 아니라 "—"(웹과 같다).
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/format/stock_name.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_trade.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_form_sheet.dart';
import 'package:groo_damda_app/features/asset/presentation/holding_format.dart';
import 'package:groo_damda_app/features/stocks/application/securities_providers.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';
import 'package:groo_damda_app/features/stocks/data/securities_repository.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/features/subscription/data/subscription_repository.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';

import '../../support/plain_text.dart';

/// 앱 언어 — 화면 글과 이름 고르기(Intl.defaultLocale)를 같이 정한다.
void _useLocale(String code) {
  final saved = Intl.defaultLocale;
  addTearDown(() => Intl.defaultLocale = saved);
  Intl.defaultLocale = code;
}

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
        'data': {'rowId': 30, 'assetName': 'x', 'assetType': 'INVESTMENT'},
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}

  List<Map<String, dynamic>> get holdings => [
    for (final h in body!['holdings'] as List)
      Map<String, dynamic>.from(h as Map),
  ];
}

/// 시세 저장소 대역 — [prices] 에 있는 종목만 시세를 준다(없는 종목은 "시세 없음").
class _Prices extends SecuritiesRepository {
  _Prices(this.prices) : super(Dio());
  final Map<String, double> prices;

  @override
  Future<List<SecuritiesQuote>> getPrices(
    List<String> symbols, {
    SecuritiesBroker? broker,
  }) async => [
    for (final s in symbols)
      if (prices[s] != null)
        SecuritiesQuote(
          symbol: s,
          price: prices[s]!,
          currency: 'KRW',
          previousClose: prices[s],
        ),
  ];

  @override
  Future<double?> getExchangeRate({
    String base = 'USD',
    String quote = 'KRW',
    SecuritiesBroker? broker,
  }) async => null;
}

const _apple = StockMasterItem(
  countryCode: 'US',
  marketCode: 'NAS',
  symbol: 'AAPL',
  nameKr: '애플',
  nameEn: 'APPLE INC',
  securityType: 'STOCK',
  currency: 'USD',
);

/// 별칭이 붙은 코드 있는 수동 줄 + 코드 없는 직접 입력 줄.
const _aliased = Asset(
  rowId: 30,
  assetName: '연금',
  assetType: 'INVESTMENT',
  balance: 0,
  isIncludedInTotal: 'Y',
  holdings: [
    AssetHolding(
      rowId: 5,
      holdingName: 'APPLE INC',
      marketCode: 'NAS',
      tossSymbol: 'AAPL',
      nameKr: '애플',
      nameEn: 'APPLE INC',
      holdingAlias: '내 애플',
      holdingValue: 100000,
    ),
    AssetHolding(rowId: 6, holdingName: '비상장', holdingValue: 1),
  ],
);

const _subscribed = MyFeatures(
  features: ['SECURITIES'],
  connectedBrokers: ['TOSS'],
);

Future<void> _open(
  WidgetTester tester, {
  required void Function(BuildContext ctx) open,
  _BodyAdapter? adapter,
  List<Asset> assets = const [],
  MyFeatures features = MyFeatures.empty,
  Map<String, double> prices = const {},
  List<Override> extra = const [],
}) async {
  _useLocale('ko');
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        assetsProvider.overrideWith((ref) async => assets),
        myFeaturesProvider.overrideWith((ref) async => features),
        securitiesRepositoryProvider.overrideWith(
          (ref) async => _Prices(prices),
        ),
        assetRepositoryProvider.overrideWith(
          (ref) async => AssetRepository(
            Dio()..httpClientAdapter = adapter ?? _BodyAdapter(),
          ),
        ),
        stockSearchProvider.overrideWith(
          (ref, q) async => q.isEmpty ? const <StockMasterItem>[] : [_apple],
        ),
        ...extra,
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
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

/// 평가금액 합계 칸에 지금 보이는 글.
String _totalText(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('holdings-total')),
        matching: find.byType(EditableText),
      ),
    )
    .controller
    .text;

/// 라벨이 [label] 인 Field 안의 입력 — 여럿이면 [index] 번째.
Finder _fieldInput(String label, {int index = 0}) => find
    .descendant(
      of: find.byWidgetPredicate((w) => w is PField && w.label == label),
      matching: find.byType(EditableText),
    )
    .at(index);

/// 보유 줄의 이름 칸(수동 줄).
Finder _holdingNameInput(AppLocalizations l) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is PInput && w.semanticLabel == l.assetHoldingItemName,
  ),
  matching: find.byType(EditableText),
);

/// 종목 추가 시트에서 [query] 로 찾아 첫 결과를 고른다.
Future<void> _searchAndPick(
  WidgetTester tester,
  AppLocalizations l,
  String query,
) async {
  await tester.tap(findText(l.assetAddStock).first);
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(EditableText).last, query);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
  await tester.tap(findText('애플').last);
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations l;
  setUpAll(() async {
    l = await AppLocalizations.delegate.load(const Locale('ko'));
  });

  group('표시 순서 — 별칭 → 언어별 마스터 → holdingName → 코드', () {
    test('pickStockName — ko / en', () {
      for (final en in [false, true]) {
        expect(
          pickStockName(
            alias: '내 애플',
            nameKr: '애플',
            nameEn: 'APPLE INC',
            holdingName: 'apple',
            symbol: 'AAPL',
            en: en,
          ),
          '내 애플',
          reason: '별칭은 언어와 무관하게 맨 앞',
        );
      }
      // 별칭 해제("") · 공백은 없는 것으로 본다
      expect(
        pickStockName(alias: '', nameKr: '애플', nameEn: 'APPLE INC', en: false),
        '애플',
      );
      expect(
        pickStockName(alias: ' ', nameKr: '애플', nameEn: 'APPLE INC', en: true),
        'APPLE INC',
      );
      expect(pickStockName(nameEn: 'APPLE INC', en: false), 'APPLE INC');
      expect(pickStockName(nameKr: '애플', en: true), '애플');
      expect(pickStockName(holdingName: '내 금', symbol: 'X', en: true), '내 금');
      expect(pickStockName(symbol: 'AAPL', en: false), 'AAPL');
    });

    test('수동 줄도 코드가 있으면 마스터 이름 · 보조 줄 코드, 별칭이 있으면 별칭', () {
      _useLocale('ko');
      const manual = AssetHolding(
        rowId: 5,
        holdingName: 'APPLE INC',
        marketCode: 'NAS',
        tossSymbol: 'AAPL',
        nameKr: '애플',
        nameEn: 'APPLE INC',
        holdingValue: 100000,
      );
      expect(manual.displayName, '애플');
      expect(manual.codeSub, 'AAPL');
      expect(manual.copyWith(holdingAlias: '내 애플').displayName, '내 애플');
      expect(manual.copyWith(holdingAlias: '내 애플').codeSub, 'AAPL');
      Intl.defaultLocale = 'en';
      expect(manual.displayName, 'APPLE INC');
      // 코드 없는 직접 입력 줄은 보조 줄 코드가 없다
      const plain = AssetHolding(holdingName: '비상장 주식', holdingValue: 1);
      expect(plain.displayName, '비상장 주식');
      expect(plain.codeSub, isNull);
    });

    test('매매 내역 — 보유가 없으면 응답의 별칭 → 마스터 → holdingKey, 코드는 수동 매매도 보조 줄에', () {
      _useLocale('ko');
      const manualSold = AssetTrade(
        rowId: 1,
        assetRowId: 30,
        tradeType: 'SELL',
        holdingKey: 'APPLE INC',
        marketCode: 'NAS',
        tossSymbol: 'AAPL',
        nameKr: '애플',
        nameEn: 'APPLE INC',
      );
      expect(tradeHoldingName(manualSold, const []), '애플');
      expect(tradeHoldingCode(manualSold, const []), 'AAPL');
      expect(
        tradeHoldingName(manualSold.copyWith(holdingAlias: '내 애플'), const []),
        '내 애플',
      );
      Intl.defaultLocale = 'en';
      expect(tradeHoldingName(manualSold, const []), 'APPLE INC');
      // 코드 없는 수동 매매 — holdingKey(항목명), 보조 줄 코드 없음
      const plain = AssetTrade(
        rowId: 2,
        assetRowId: 30,
        tradeType: 'BUY',
        holdingKey: '비상장 주식',
      );
      expect(tradeHoldingName(plain, const []), '비상장 주식');
      expect(tradeHoldingCode(plain, const []), isNull);
      // 보유에 있으면 보유의 별칭이 이긴다
      Intl.defaultLocale = 'ko';
      const held = AssetHolding(
        rowId: 5,
        holdingName: 'APPLE INC',
        tossSymbol: 'AAPL',
        nameKr: '애플',
        holdingAlias: '노후 애플',
      );
      expect(tradeHoldingName(manualSold, const [held]), '노후 애플');
      expect(tradeHoldingCode(manualSold, const [held]), 'AAPL');
    });

    test(
      '응답 파싱 — 보유 holdingAlias, 매매 marketCode · tossSymbol · holdingAlias',
      () {
        final h = AssetHolding.fromJson(const {
          'rowId': 1,
          'linked': false,
          'holdingName': 'APPLE INC',
          'marketCode': 'NAS',
          'tossSymbol': 'AAPL',
          'holdingAlias': '내 애플',
        });
        expect(h.holdingAlias, '내 애플');
        expect(h.tossSymbol, 'AAPL');
        final t = AssetTrade.fromJson(const {
          'rowId': 1,
          'assetRowId': 2,
          'tradeType': 'BUY',
          'holdingKey': 'APPLE INC',
          'marketCode': 'NAS',
          'tossSymbol': 'AAPL',
          'holdingAlias': '내 애플',
        });
        expect(t.marketCode, 'NAS');
        expect(t.tossSymbol, 'AAPL');
        expect(t.holdingAlias, '내 애플');
      },
    );
  });

  group('저장 본문 — 수동 줄 코드 · 별칭 Patch', () {
    test(
      '수동 주식 줄의 코드 · 시장, 별칭 값 · 해제(""), 별칭 null 은 키 없음, 금 줄은 코드를 안 싣는다',
      () async {
        final adapter = _BodyAdapter();
        await AssetRepository(Dio()..httpClientAdapter = adapter).create(
          assetName: '증권',
          assetType: 'INVESTMENT',
          holdings: const [
            AssetHolding(
              holdingName: 'APPLE INC',
              marketCode: 'NAS',
              tossSymbol: 'AAPL',
              holdingAlias: '내 애플',
              holdingValue: 100000,
            ),
            AssetHolding(
              rowId: 7,
              holdingName: '삼성전자',
              tossSymbol: '005930',
              holdingAlias: '',
              holdingValue: 1,
            ),
            AssetHolding(holdingName: '비상장', holdingValue: 1),
            AssetHolding(
              holdingType: AssetHoldingType.gold,
              holdingName: '금괴',
              tossSymbol: 'AAPL',
              marketCode: 'NAS',
              holdingValue: 1,
            ),
            AssetHolding(
              linked: true,
              tossSymbol: 'SPY',
              quantity: '1',
              holdingAlias: '노후 S&P',
            ),
          ],
        );
        final [set, clear, plain, gold, linked] = adapter.holdings;
        expect(set['linked'], isFalse);
        expect(set['marketCode'], 'NAS');
        expect(set['tossSymbol'], 'AAPL');
        expect(set['holdingName'], 'APPLE INC');
        expect(set['holdingAlias'], '내 애플');
        expect(clear['holdingAlias'], '');
        expect(clear['tossSymbol'], '005930');
        expect(clear.containsKey('marketCode'), isFalse);
        for (final k in ['tossSymbol', 'marketCode', 'holdingAlias']) {
          expect(plain.containsKey(k), isFalse, reason: '$k — 없음 = 유지');
          expect(gold.containsKey(k), isFalse, reason: '금 · 코인은 코드 400');
        }
        expect(linked['holdingAlias'], '노후 S&P');
      },
    );

    testWidgets('비구독 — 검색으로 고른 줄은 코드 · 시장을 싣고 주식이다(금만 든 자산에서도)', (
      tester,
    ) async {
      final adapter = _BodyAdapter();
      const goldOnly = Asset(
        rowId: 30,
        assetName: '금 통장',
        assetType: 'INVESTMENT',
        balance: 0,
        isIncludedInTotal: 'Y',
        holdings: [
          AssetHolding(
            rowId: 1,
            holdingType: AssetHoldingType.gold,
            holdingName: '금 10g',
            holdingValue: 900000,
          ),
        ],
      );
      await _open(
        tester,
        adapter: adapter,
        assets: const [goldOnly],
        open: (ctx) => showInvestmentEditDialog(ctx, goldOnly),
      );
      await _searchAndPick(tester, l, '애플');
      // 화면은 마스터 이름(ko) 그대로 — 수동 줄이라 이름 칸에 든다
      final names = tester.widgetList<EditableText>(_holdingNameInput(l));
      expect(names.map((e) => e.controller.text), contains('애플'));

      await tester.tap(findText(l.actionSave).last);
      await tester.pumpAndSettle();
      final added = adapter.holdings.last;
      expect(added['linked'], isFalse);
      expect(added['holdingType'], 'STOCK');
      expect(added['marketCode'], 'NAS');
      expect(added['tossSymbol'], 'AAPL');
      expect(added['holdingName'], '애플');
      expect(added.containsKey('holdingAlias'), isFalse);
      expect(adapter.holdings.first['holdingType'], 'GOLD');
    });

    testWidgets('코드가 있는 수동 줄의 이름을 고치면 holdingAlias, holdingName 은 그대로', (
      tester,
    ) async {
      final adapter = _BodyAdapter();
      await _open(
        tester,
        adapter: adapter,
        assets: const [_aliased],
        open: (ctx) => showInvestmentEditDialog(ctx, _aliased),
      );
      final inputs = _holdingNameInput(l);
      expect(
        tester.widget<EditableText>(inputs.at(0)).controller.text,
        '내 애플',
        reason: '이름 칸은 보이는 이름(별칭)으로 연다',
      );
      await tester.enterText(inputs.at(0), '노후 애플');
      // 코드 없는 직접 입력 줄은 종전대로 holdingName 을 고친다(그 이름이 곧 키)
      await tester.enterText(inputs.at(1), '비상장 A');
      await tester.pump();
      await tester.tap(findText(l.actionSave).last);
      await tester.pumpAndSettle();
      final [apple, plain] = adapter.holdings;
      expect(apple['holdingAlias'], '노후 애플');
      expect(apple['holdingName'], 'APPLE INC');
      expect(apple['tossSymbol'], 'AAPL');
      expect(apple['marketCode'], 'NAS');
      expect(plain['holdingName'], '비상장 A');
      expect(plain.containsKey('holdingAlias'), isFalse);
    });

    testWidgets('별칭이 있던 줄의 이름 칸을 비우면 해제("") — 자리 글은 기본 이름', (tester) async {
      final adapter = _BodyAdapter();
      await _open(
        tester,
        adapter: adapter,
        assets: const [_aliased],
        open: (ctx) => showInvestmentEditDialog(ctx, _aliased),
      );
      await tester.enterText(_holdingNameInput(l).at(0), '');
      await tester.pump();
      final input = tester.widget<PInput>(
        find
            .byWidgetPredicate(
              (w) => w is PInput && w.semanticLabel == l.assetHoldingItemName,
            )
            .first,
      );
      expect(input.placeholder, '애플');
      await tester.tap(findText(l.actionSave).last);
      await tester.pumpAndSettle();
      final apple = adapter.holdings.first;
      expect(apple['holdingAlias'], '');
      expect(apple['holdingName'], 'APPLE INC');
    });

    testWidgets('별칭 없는 코드 줄 — 손대지 않으면 holdingAlias 키가 없다(유지)', (tester) async {
      const asset = Asset(
        rowId: 30,
        assetName: '연금',
        assetType: 'INVESTMENT',
        balance: 0,
        isIncludedInTotal: 'Y',
        holdings: [
          AssetHolding(
            rowId: 5,
            holdingName: 'APPLE INC',
            tossSymbol: 'AAPL',
            nameKr: '애플',
            holdingValue: 100000,
          ),
        ],
      );
      final adapter = _BodyAdapter();
      await _open(
        tester,
        adapter: adapter,
        assets: const [asset],
        open: (ctx) => showInvestmentEditDialog(ctx, asset),
      );
      expect(
        tester.widget<EditableText>(_holdingNameInput(l)).controller.text,
        '애플',
      );
      // 기본 이름과 같은 글로 다시 쳐도 별칭이 생기지 않는다
      await tester.enterText(_holdingNameInput(l), '애플');
      await tester.pump();
      await tester.tap(findText(l.actionSave).last);
      await tester.pumpAndSettle();
      expect(adapter.holdings.single.containsKey('holdingAlias'), isFalse);
    });
  });

  testWidgets('보유 수량 — 쓰는 동안 천 단위 쉼표, 저장 본문에는 쉼표가 없다', (tester) async {
    final adapter = _BodyAdapter();
    const asset = Asset(
      rowId: 30,
      assetName: '연금',
      assetType: 'INVESTMENT',
      balance: 0,
      isIncludedInTotal: 'Y',
      holdings: [
        AssetHolding(
          rowId: 1,
          holdingType: AssetHoldingType.crypto,
          holdingName: '도지',
          quantity: '12345.5',
          holdingValue: 1,
        ),
      ],
    );
    await _open(
      tester,
      adapter: adapter,
      assets: const [asset],
      open: (ctx) => showInvestmentEditDialog(ctx, asset),
    );
    final qty = _fieldInput(l.assetHoldingQuantity);
    expect(
      tester.widget<EditableText>(qty).controller.text,
      '12,345.5',
      reason: '처음 값도 쉼표로 연다',
    );
    await tester.enterText(qty, '1234567.12345678');
    await tester.pump();
    expect(
      tester.widget<EditableText>(qty).controller.text,
      '1,234,567.12345678',
    );
    await tester.tap(findText(l.actionSave).last);
    await tester.pumpAndSettle();
    expect(adapter.holdings.single['quantity'], '1234567.12345678');
  });

  group('평가금액 합계 칸', () {
    testWidgets('D1 추가 폼 — 수동 보유 300,000 을 넣으면 칸도 300,000(머리와 같다)', (
      tester,
    ) async {
      await _open(tester, open: showInvestmentAddDialog);
      // 검색에 없는 이름 → 직접 추가 줄
      await tester.tap(findText(l.assetAddStock).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).last, '비상장');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(findText(l.assetHoldingAddManual('비상장')).last);
      await tester.pumpAndSettle();
      expect(_totalText(tester), '0');

      await tester.enterText(_fieldInput(l.assetHoldingValueLabel), '300000');
      await tester.pump();
      expect(findText('1종목 · 300,000원'), findsOneWidget);
      expect(_totalText(tester), '300,000');
    });

    testWidgets('D1 수정 폼 — 300,000 → 350,000 으로 바꾸면 칸도 350,000', (
      tester,
    ) async {
      const asset = Asset(
        rowId: 30,
        assetName: '연금',
        assetType: 'INVESTMENT',
        balance: 300000,
        isIncludedInTotal: 'Y',
        holdings: [
          AssetHolding(rowId: 1, holdingName: '비상장', holdingValue: 300000),
        ],
      );
      await _open(
        tester,
        assets: const [asset],
        open: (ctx) => showInvestmentEditDialog(ctx, asset),
      );
      expect(_totalText(tester), '300,000');
      await tester.enterText(_fieldInput(l.assetHoldingValueLabel), '350000');
      await tester.pump();
      expect(_totalText(tester), '350,000');
    });

    const mixed = Asset(
      rowId: 30,
      assetName: '연금',
      assetType: 'INVESTMENT',
      balance: 450000,
      isIncludedInTotal: 'Y',
      holdings: [
        AssetHolding(
          rowId: 1,
          linked: true,
          tossSymbol: '005930',
          quantity: '10',
          holdingValue: 250000,
        ),
        AssetHolding(rowId: 2, holdingName: '비상장', holdingValue: 200000),
      ],
    );

    testWidgets('C — 시세를 모르는 연동 줄이 있으면 수동 합(200,000)이 아니라 "—"', (tester) async {
      await _open(
        tester,
        assets: const [mixed],
        features: _subscribed,
        prices: const {}, // 이 종목만 시세가 없다(받기는 성공)
        open: (ctx) => showInvestmentEditDialog(ctx, mixed),
      );
      expect(_totalText(tester), '—');
      expect(findText('2종목 · —'), findsOneWidget);
      expect(findText('2종목 · 200,000원'), findsNothing);
    });

    testWidgets('C — 비구독(시세 꺼짐)이어도 연동 줄 평가를 모르니 "—"', (tester) async {
      await _open(
        tester,
        assets: const [mixed],
        open: (ctx) => showInvestmentEditDialog(ctx, mixed),
      );
      expect(_totalText(tester), '—');
    });

    testWidgets('C 대조 — 시세가 있으면 연동 + 수동 합(25,000 × 10 + 200,000)', (
      tester,
    ) async {
      await _open(
        tester,
        assets: const [mixed],
        features: _subscribed,
        prices: const {'005930': 25000},
        open: (ctx) => showInvestmentEditDialog(ctx, mixed),
      );
      expect(_totalText(tester), '450,000');
      expect(findText('2종목 · 450,000원'), findsOneWidget);
    });
  });
}
