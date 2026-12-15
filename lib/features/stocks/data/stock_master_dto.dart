/// 종목 마스터 DTO (백엔드 `/api/v1/stocks` — stock_master, KIS daily 동기화).
/// 국내(KOSPI/KOSDAQ/KONEX/업종지수) + 해외(미국·중국·일본·홍콩·베트남 …). 미국은 시장 `US` 하나, 거래소는 [StockMasterItem.exchangeCode].
library;

/// KRX 금시장 — 금현물 상품(금 99.99_1Kg · 미니금 99.99_100g)이 드는 시장코드. 종목 검색은 시장을 안 주면 이 시장을
/// 빼고, 금 추가 시트가 이 값으로 두 상품만 받는다. 시세는 g 당 원화다(나무 금현물).
const String kKrxGoldMarket = 'KRX_GOLD';

class StockMasterItem {
  const StockMasterItem({
    required this.countryCode,
    required this.marketCode,
    required this.symbol,
    required this.nameKr,
    required this.securityType,
    required this.currency,
    this.exchangeCode,
    this.standardCode,
    this.nameEn,
  });

  /// KR, US, CN, JP, HK, VN
  final String countryCode;

  /// KOSPI, KOSDAQ, KONEX, KRX_IDX, KRX_GOLD, US, SHS, SHI, SZS, SZI, TSE, HKS, HNX, HSX, ASX, GER, LSE, JKT
  final String marketCode;

  /// 거래소 — 미국은 NASDAQ · NYSE · NYSE_AMERICAN · CBOE · OTC · TXSE, 그 밖은 [marketCode] 와 같은 값.
  /// 아직 못 채운 행이면 null — 화면은 `exchangeCode ?? marketCode` 로 읽는다(`stockExchangeLabel`).
  final String? exchangeCode;
  final String symbol;
  final String nameKr;

  /// STOCK, ETF, INDEX, WARRANT, COMMODITY(금현물)
  final String securityType;
  final String currency;
  final String? standardCode;
  final String? nameEn;

  factory StockMasterItem.fromJson(Map<String, dynamic> j) => StockMasterItem(
    countryCode: (j['countryCode'] as String?) ?? '',
    marketCode: (j['marketCode'] as String?) ?? '',
    symbol: (j['symbol'] as String?) ?? '',
    nameKr: (j['nameKr'] as String?) ?? '',
    securityType: (j['securityType'] as String?) ?? '',
    currency: (j['currency'] as String?) ?? '',
    exchangeCode: j['exchangeCode'] as String?,
    standardCode: j['standardCode'] as String?,
    nameEn: j['nameEn'] as String?,
  );
}
