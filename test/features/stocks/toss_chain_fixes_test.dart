// 앱 증권 체인 코드 검수(code-i13-app-chain.md) 중 13-1 몫 — 재조회 실패 · 시간 경과 · 백그라운드 · 통화 · KeepAlive.
// 전일 종가 · 장 상태는 서버가 정한다(`/securities/prices` 의 previousClose · `/securities/market-status`).
// (사용자 지시: 만들기만 하고 로컬에서 돌리지 않는다 — CI 가 돈다)

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/lifecycle/screen_visibility.dart';
import 'package:groo_damda_app/features/stocks/application/securities_providers.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_model.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';
import 'package:groo_damda_app/features/stocks/data/watch_dto.dart';
import 'package:groo_damda_app/features/stocks/presentation/stock_market_label.dart';
import 'package:groo_damda_app/features/stocks/presentation/market_state.dart';
import 'package:groo_damda_app/features/stocks/presentation/toss_stocks_view.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations_ko.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import '../../support/overrides.dart';
import '../../support/securities_fixtures.dart';

String _plain(Text w) => (w.data ?? w.textSpan?.toPlainText() ?? '')
    .replaceAll('⁠', '')
    .replaceAll('​', '');
Finder _t(String s) =>
    find.byWidgetPredicate((w) => w is Text && _plain(w) == s);
Finder _tc(String s) =>
    find.byWidgetPredicate((w) => w is Text && _plain(w).contains(s));

class _Fg extends AppForegroundNotifier {
  _Fg(this.initial);
  final bool initial;
  @override
  bool build() => initial;
  void set(bool v) => state = v;
}

SecuritiesHoldings _holdings() => holdingsOf(
  const [],
  totalKrw: const SecuritiesHoldingSummary(
    currency: 'KRW',
    count: 0,
    purchaseAmount: 1000000,
    evalAmount: 1200000,
    profitLoss: 200000,
    profitRate: 20,
    dailyProfitLoss: 0,
    dailyProfitRate: 0,
  ),
);

SecuritiesInstrument _info({String? currency, bool? suspended}) =>
    SecuritiesInstrument(
      symbol: 'A1',
      name: '가',
      marketCode: currency == 'USD' ? 'NAS' : 'KOSPI',
      securityType: 'STOCK',
      currency: currency,
      tradingSuspended: suspended,
    );

List<Override> _base({
  Future<SecuritiesHoldings> Function()? holdings,
  Future<List<SecuritiesQuote>> Function(String)? prices,
  Future<SecuritiesInstrument?> Function()? info,
  Future<SecuritiesOrderbook?> Function()? orderbook,
  void Function(String)? onCall,
  bool foreground = true,
}) => [
  ...securitiesQuietOverrides(),
  appForegroundProvider.overrideWith(() => _Fg(foreground)),
  securitiesHoldingsProvider.overrideWith((ref, b) async {
    onCall?.call('holdings');
    return holdings == null ? emptyHoldings : await holdings();
  }),
  securitiesExchangeRateProvider.overrideWith((ref, b) async {
    onCall?.call('fx');
    return 1385.2;
  }),
  watchGroupsProvider.overrideWith((ref) async => <StockWatchGroup>[]),
  securitiesMarketStatusProvider.overrideWith((ref, k) async {
    onCall?.call('marketStatus');
    return const SecuritiesMarketStatus();
  }),
  tossIndicatorPricesProvider.overrideWith((ref) async {
    onCall?.call('indicators');
    return const [];
  }),
  tossIndicatorClosesProvider.overrideWith((ref, s) async => const <double>[]),
  securitiesPricesProvider.overrideWith((ref, key) async {
    onCall?.call('prices');
    return prices == null ? <SecuritiesQuote>[] : await prices(key.symbols);
  }),
  securitiesOrderbookProvider.overrideWith((ref, s) async {
    onCall?.call('orderbook');
    return orderbook == null ? null : await orderbook();
  }),
  securitiesInstrumentProvider.overrideWith(
    (ref, s) async => info == null ? null : await info(),
  ),
  securitiesCashProvider.overrideWith(
    (ref, k) async => SecuritiesCash(currency: k.currency, orderable: 1),
  ),
  securitiesDailyCandlesProvider.overrideWith((ref, s) async {
    onCall?.call('today');
    return const SecuritiesCandlePage(candles: []);
  }),
  securitiesInvestorTradingProvider.overrideWith((ref, s) async {
    onCall?.call('investor');
    return const <InvestorTradingDay>[];
  }),
  stockSearchProvider.overrideWith((ref, q) async => const []),
];

Widget _app(Widget home, List<Override> o) => ProviderScope(
  // 시험이 _base 뒤에 붙인 덮개가 이긴다 — riverpod 3 은 같은 provider 를 두 번 덮으면 멈춘다
  overrides: lastOverrideWins(o),
  child: MaterialApp(
    theme: GrooTheme.light(),
    locale: const Locale('ko'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  ),
);

void _tall(WidgetTester t, {double h = 3000}) {
  t.view.physicalSize = Size(360 * 3, h * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

Future<void> _run(WidgetTester t, int seconds) async {
  for (var i = 0; i < seconds * 2; i++) {
    await t.pump(const Duration(milliseconds: 500));
  }
}

void main() {
  tearDown(() => stocksNow = DateTime.now);

  group('시장의 오늘 — 오늘 시세의 오늘 봉을 고르는 날짜', () {
    test('한국 새벽 3시 미국 종목은 아직 전날(동부), 국내는 한국 날짜', () {
      // 2026-10-30 03:00 KST = 2026-10-29 18:00 UTC
      final now = DateTime.utc(2026, 10, 29, 18);
      expect(marketToday('AAPL', now), '2026-10-29');
      expect(marketToday('005930', now), '2026-10-30');
    });
  });

  group('체결 시각 — 오프셋은 한국 시각으로, 없으면 벽시계 (웹 tradeClock)', () {
    test('Z · -04:00 · +09:00', () {
      expect(clock12Minutes('2026-10-29T14:11:12Z'), '오후 11:11');
      expect(clock12Minutes('2026-10-29T10:11:12-04:00'), '오후 11:11');
      expect(clock12Minutes('2026-10-29T23:11:12+09:00'), '오후 11:11');
    });
    test('오프셋 없는 글은 그대로', () {
      expect(clock12Minutes('10:11:12'), '오전 10:11');
    });
  });

  group('거래소 표 — KR_ETC · US_ETC (웹과 한 벌)', () {
    test('국내 기타 · 미국 기타', () {
      final l = AppLocalizationsKo();
      expect(stockMarketLabel(l, 'KR_ETC'), '국내 기타');
      expect(stockMarketLabel(l, 'US_ETC'), '미국 기타');
    });
  });

  // ── H2 재조회 실패에도 값을 둔다 ─────────────────────────────────────────
  testWidgets('H2 폴링 한 번 실패해도 평가금액이 0원이 되지 않는다', (tester) async {
    _tall(tester);
    var n = 0;
    await tester.pumpWidget(
      _app(
        const Scaffold(body: TossStocksView()),
        _base(
          holdings: () async {
            n++;
            if (n >= 2) throw StateError('x');
            return _holdings();
          },
        ),
      ),
    );
    await _run(tester, 2);
    expect(_tc('1,200,000원'), findsWidgets);
    await _run(tester, 12); // 10초 타이머가 재조회 → 실패
    expect(n, greaterThanOrEqualTo(2));
    expect(_tc('1,200,000원'), findsWidgets, reason: '이전 값이 남는다');
    expect(_t('0원'), findsNothing);
    expect(_t('내 투자를 불러오지 못했어요'), findsNothing);
  });

  // ── H3 시장 띠가 굳지 않는다 ──────────────────────────────────────────────
  testWidgets('H3 지수 · 환율 · 장 상태는 60초마다 다시 받는다', (tester) async {
    _tall(tester);
    final calls = <String, int>{};
    await tester.pumpWidget(
      _app(
        const Scaffold(body: TossStocksView()),
        _base(onCall: (k) => calls[k] = (calls[k] ?? 0) + 1),
      ),
    );
    await _run(tester, 2);
    calls.clear();
    await _run(tester, 125);
    expect(calls['indicators'], greaterThanOrEqualTo(2));
    expect(calls['fx'], greaterThanOrEqualTo(2));
    // 국내 · 미국 두 시장 × 두 번 — 장 상태가 처음 값으로 굳지 않는다(앱을 켜 둔 채 날이 바뀌어도 서버가 새로 정한다)
    expect(calls['marketStatus'], greaterThanOrEqualTo(4));
  });

  // ── H4 백그라운드에서는 멈춘다 ───────────────────────────────────────────
  testWidgets('H4 앱이 뒤로 가 있으면 목록 폴링이 멈추고, 돌아오면 바로 다시 받는다', (tester) async {
    _tall(tester);
    final calls = <String, int>{};
    late ProviderContainer container;
    await tester.pumpWidget(
      _app(
        const Scaffold(body: TossStocksView()),
        _base(foreground: false, onCall: (k) => calls[k] = (calls[k] ?? 0) + 1),
      ),
    );
    container = ProviderScope.containerOf(
      tester.element(find.byType(TossStocksView)),
    );
    await _run(tester, 2);
    calls.clear();
    await _run(tester, 70);
    expect(calls['holdings'] ?? 0, 0);
    expect(calls['indicators'] ?? 0, 0);
    (container.read(appForegroundProvider.notifier) as _Fg).set(true);
    await _run(tester, 2);
    expect(calls['holdings'], greaterThanOrEqualTo(1), reason: '돌아오면 바로');
  });

  // ── M8 · M9 · M10 상세 ───────────────────────────────────────────────────
  group('상세 — 시세 실패 · 거래상태 · 통화', () {
    Future<void> pump(WidgetTester t, List<Override> o) async {
      _tall(t);
      await t.pumpWidget(_app(const TossStockDetailPage(symbol: 'A1'), o));
      await _run(t, 2);
    }

    testWidgets('M8 시세 조회가 실패하면 "토스 시세 미지원" 을 띄우지 않는다', (tester) async {
      await pump(tester, _base(prices: (_) async => throw StateError('x')));
      expect(_tc('미지원'), findsNothing);
      expect(_t('시세를 불러오지 못했어요'), findsOneWidget);
      expect(_t('다시 시도'), findsWidgets);
      // 웹 BandFailure 와 같은 Result Section — 아이콘 · 제목 · 설명 · [다시 시도] (구역 안 = medium)
      expect(_t('잠시 뒤 다시 시도해주세요.'), findsWidgets);
      expect(find.byType(PResultSection), findsWidgets);
    });

    testWidgets('M8 응답은 왔는데 값이 없으면 "미지원"', (tester) async {
      await pump(tester, _base(prices: (_) async => <SecuritiesQuote>[]));
      expect(_tc('미지원'), findsOneWidget);
    });

    testWidgets('M9 정보가 없으면(빈 응답) 거래상태 "정상" 을 지어내지 않는다', (tester) async {
      await pump(tester, _base());
      expect(_t('정상'), findsNothing);
    });

    testWidgets('M9 미국 종목(거래정지 칸 null)은 거래상태 줄을 뺀다', (tester) async {
      await pump(tester, _base(info: () async => _info(currency: 'USD')));
      expect(_t('정상'), findsNothing);
      expect(_t('거래상태'), findsNothing);
    });

    testWidgets('M9 국내 종목 정보가 있으면 정상 · 거래정지가 보인다', (tester) async {
      await pump(
        tester,
        _base(info: () async => _info(currency: 'KRW', suspended: false)),
      );
      expect(_t('정상'), findsOneWidget);
    });

    testWidgets('M10 통화를 모르면 "원" 을 붙이지 않는다(숫자만)', (tester) async {
      await pump(
        tester,
        _base(
          prices: (_) async => [quoteOf('A1', 190, currency: '')],
          orderbook: () async => const SecuritiesOrderbook(
            asks: [SecuritiesOrderbookLevel(price: '190', volume: '10')],
            bids: [SecuritiesOrderbookLevel(price: '189', volume: '20')],
          ),
        ),
      );
      expect(_tc('190원'), findsNothing);
      expect(_t('190'), findsWidgets);
    });

    testWidgets('N6 앱이 뒤로 가 있으면 오늘 시세 60초 타이머가 돌지 않는다', (tester) async {
      final calls = <String>[];
      await pump(tester, _base(onCall: calls.add, foreground: false));
      final first = calls.where((c) => c == 'today').length;
      await _run(tester, 130);
      expect(
        calls.where((c) => c == 'today').length,
        first,
        reason: '앱을 내렸는데 일봉을 불렀다',
      );
    });

    testWidgets('N7 통화를 모르는 동안 투자자별을 부르지 않고 일별 시세에 "원" 을 붙이지 않는다', (
      tester,
    ) async {
      final calls = <String>[];
      await pump(tester, [
        ..._base(
          onCall: calls.add,
          prices: (_) async => [quoteOf('A1', 190, currency: '')],
        ),
        securitiesDailyCandlesProvider.overrideWith(
          (ref, a) async => SecuritiesCandlePage(
            candles: [
              for (var d = 20; d <= 28; d++)
                SecuritiesCandle(
                  timestamp: '2026-10-${d}T00:00:00-04:00',
                  openPrice: '1',
                  highPrice: '1',
                  lowPrice: '1',
                  closePrice: '${190 + d}',
                  volume: '10',
                ),
            ],
          ),
        ),
      ]);
      expect(
        calls,
        isNot(contains('investor')),
        reason: '통화를 모르는 미국 종목으로 투자자별이 나갔다',
      );
      expect(_tc('원'), findsNothing, reason: '통화를 모르는데 "원" 이 붙었다');
    });

    testWidgets('M10 시세 응답의 통화(USD)를 쓴다', (tester) async {
      await pump(
        tester,
        _base(prices: (_) async => [quoteOf('A1', 189.52, currency: 'USD')]),
      );
      expect(_tc(r'$189.52'), findsWidgets);
    });

    testWidgets('M2 키-값 줄은 ds List 높이 그대로(덮어쓴 여백 없음)', (tester) async {
      await pump(tester, _base(info: () async => _info(currency: 'KRW')));
      final items = tester.widgetList<PListItem>(find.byType(PListItem));
      expect(items, isNotEmpty);
      expect(items.every((i) => i.verticalPadding == null), isTrue);
    });
  });

  // ── M13 스크롤 왕복에도 고른 탭을 지킨다 ──────────────────────────────────
  testWidgets('M13 호가 · 체결의 고른 탭이 스크롤을 오가도 유지된다', (tester) async {
    _tall(tester, h: 700);
    await tester.pumpWidget(
      _app(const TossStockDetailPage(symbol: 'A1'), [
        ..._base(
          orderbook: () async => const SecuritiesOrderbook(
            asks: [SecuritiesOrderbookLevel(price: '75100', volume: '10')],
            bids: [SecuritiesOrderbookLevel(price: '75000', volume: '20')],
          ),
        ),
        // 체결이 있어야 체결 탭에 '체결시각' 머리가 선다(없으면 "체결 내역이 없어요")
        securitiesTradesProvider.overrideWith(
          (ref, s) async => const [
            SecuritiesTrade(price: '75100', volume: '3', timestamp: '10:11:12'),
          ],
        ),
      ]),
    );
    await _run(tester, 2);
    await tester.scrollUntilVisible(
      _t('체결'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(_t('체결'));
    await _run(tester, 1);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -2500));
    await _run(tester, 1);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2500));
    await _run(tester, 1);
    await tester.scrollUntilVisible(
      _t('체결시각'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(_t('체결시각'), findsOneWidget, reason: '호가로 돌아가지 않는다');
  });
}
