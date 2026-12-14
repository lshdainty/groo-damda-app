// 증권 공통 응답(`/securities/**`) 시험용 값 — 토스 · 나무 탭 시험이 같은 모양을 쓴다.
import 'package:flutter_riverpod/misc.dart' show Override;

import 'package:groo_damda_app/features/stocks/application/securities_providers.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';

/// 보유 한 종목. 금액은 그 종목 통화 기준, 수익률은 %.
SecuritiesHolding holdingOf(
  String symbol, {
  String currency = 'KRW',
  String? name,
  double quantity = 1,
  double eval = 0,
  double? purchase,
  double pnl = 0,
  double? rate,
  double? avg,
  double? price,
  double? daily,
  double? sellable,
  double? commission,
  double? tax,
}) => SecuritiesHolding(
  symbol: symbol,
  name: name ?? symbol,
  currency: currency,
  quantity: quantity,
  sellableQuantity: sellable,
  avgPrice: avg ?? (quantity > 0 ? (purchase ?? eval - pnl) / quantity : 0),
  currentPrice: price ?? (quantity > 0 ? eval / quantity : 0),
  purchaseAmount: purchase ?? eval - pnl,
  evalAmount: eval,
  profitLoss: pnl,
  profitRate:
      rate ??
      (((purchase ?? eval - pnl) > 0)
          ? pnl / (purchase ?? eval - pnl) * 100
          : 0),
  dailyProfitLoss: daily,
  commission: commission,
  tax: tax,
);

/// 통화 하나의 요약 — 종목들의 합(서버가 세는 것과 같은 셈).
SecuritiesHoldingSummary summaryOf(
  String currency,
  List<SecuritiesHolding> items, {
  double? daily,
  double? dailyRate,
}) {
  final eval = items.fold<double>(0, (s, h) => s + (h.evalAmount ?? 0));
  final pnl = items.fold<double>(0, (s, h) => s + (h.profitLoss ?? 0));
  final purchase = eval - pnl;
  return SecuritiesHoldingSummary(
    currency: currency,
    count: items.length,
    purchaseAmount: purchase,
    evalAmount: eval,
    profitLoss: pnl,
    profitRate: purchase > 0 ? pnl / purchase * 100 : 0,
    dailyProfitLoss: daily,
    dailyProfitRate: dailyRate,
  );
}

/// 보유 전체 — 통화별 요약을 종목에서 센다. [fx] 를 주면 원화 합계도 센다(달러만 환산한다).
SecuritiesHoldings holdingsOf(
  List<SecuritiesHolding> items, {
  double? fx,
  SecuritiesHoldingSummary? totalKrw,
  String? asOf,
}) {
  final currencies = [for (final c in items.map((h) => h.currency).toSet()) c];
  final byCurrency = [
    for (final c in currencies)
      summaryOf(c, [
        for (final h in items)
          if (h.currency == c) h,
      ]),
  ];
  SecuritiesHoldingSummary? total = totalKrw;
  final foreign = currencies.any((c) => c != 'KRW');
  if (total == null && items.isNotEmpty && (!foreign || fx != null)) {
    double rate(String c) => c == 'KRW' ? 1 : fx!;
    var eval = 0.0, pnl = 0.0;
    for (final s in byCurrency) {
      eval += (s.evalAmount ?? 0) * rate(s.currency);
      pnl += (s.profitLoss ?? 0) * rate(s.currency);
    }
    final purchase = eval - pnl;
    total = SecuritiesHoldingSummary(
      currency: 'KRW',
      count: items.length,
      purchaseAmount: purchase,
      evalAmount: eval,
      profitLoss: pnl,
      profitRate: purchase > 0 ? pnl / purchase * 100 : 0,
    );
  }
  return SecuritiesHoldings(
    items: items,
    byCurrency: byCurrency,
    totalKrw: total,
    asOf: asOf,
  );
}

/// 빈 보유.
const emptyHoldings = SecuritiesHoldings(items: [], byCurrency: []);

/// 현재가 한 종목.
SecuritiesQuote quoteOf(
  String symbol,
  double price, {
  String currency = 'KRW',
  double? previousClose,
  String? marketState,
}) => SecuritiesQuote(
  symbol: symbol,
  price: price,
  currency: currency,
  previousClose: previousClose,
  marketState: marketState,
);

/// 증권 조회를 모두 조용한 빈 값으로 — 시험이 재려는 provider 는 [skip] 에 넣고 따로 덮는다(같은 family 를 두 번 덮을 수 없다).
List<Override> securitiesQuietOverrides({
  SecuritiesHoldings holdings = emptyHoldings,
  double? fx,
  Set<Object> skip = const {},
}) => [
  if (!skip.contains(securitiesHoldingsProvider))
    securitiesHoldingsProvider.overrideWith((ref, b) async => holdings),
  if (!skip.contains(securitiesExchangeRateProvider))
    securitiesExchangeRateProvider.overrideWith((ref, b) async => fx),
  if (!skip.contains(securitiesPricesProvider))
    securitiesPricesProvider.overrideWith((ref, k) async => const []),
  if (!skip.contains(securitiesInstrumentProvider))
    securitiesInstrumentProvider.overrideWith((ref, k) async => null),
  if (!skip.contains(securitiesOrderbookProvider))
    securitiesOrderbookProvider.overrideWith((ref, k) async => null),
  if (!skip.contains(securitiesTradesProvider))
    securitiesTradesProvider.overrideWith((ref, k) async => const []),
  if (!skip.contains(securitiesDailyCandlesProvider))
    securitiesDailyCandlesProvider.overrideWith(
      (ref, k) async => const SecuritiesCandlePage(candles: []),
    ),
  if (!skip.contains(securitiesQuoteProvider))
    securitiesQuoteProvider.overrideWith(
      (ref, k) async =>
          const SecuritiesQuoteBundle(quote: SecuritiesQuoteDetail()),
    ),
  if (!skip.contains(securitiesInvestorTradingProvider))
    securitiesInvestorTradingProvider.overrideWith((ref, k) async => const []),
  if (!skip.contains(securitiesMarketStatusProvider))
    securitiesMarketStatusProvider.overrideWith(
      (ref, k) async => const SecuritiesMarketStatus(),
    ),
  if (!skip.contains(securitiesCashProvider))
    securitiesCashProvider.overrideWith(
      (ref, k) async => SecuritiesCash(currency: k.currency),
    ),
];
