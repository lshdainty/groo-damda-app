/// 증권사 무관 공통 응답 모양 — 백엔드 `/api/v1/securities/**`(공통 DTO `securities/service/dto`) 미러.
///
/// 토스 · 나무 탭이 **같은 모양**을 받는다. 증권사마다 다른 필드 이름 · 단위(토스 수익률 비율 → %, 나무 원화 · 달러 잔고
/// 합치기, 토스 전일 종가 채우기)는 서버가 흡수한다. 그래서 화면은 증권사를 몰라도 되고, 탭은 [SecuritiesBroker] 인자 하나로
/// 갈린다.
///
/// **숫자 규칙(서버와 같다)** — 계산용 칸(시세 `price` · `previousClose` · 환율 `rate`)은 JSON 숫자, 표시용 칸은 문자열이다.
/// 문자열 칸도 혹시 숫자로 와도 깨지지 않게 `'$v'` 로 읽는다. 빈 문자열은 null 로 본다(값 없는 줄은 화면이 그리지 않는다).
/// 수익률(`profitRate` · `dailyProfitRate`)은 **% 문자열**이다.
library;

/// 연동 증권사 — 서버 `SecuritiesBroker` 코드(`TOSS` · `NAMU`).
enum SecuritiesBroker {
  toss('TOSS'),
  namu('NAMU');

  const SecuritiesBroker(this.code);

  /// 요청의 `broker` 쿼리 값.
  final String code;
}

String? _s(Object? v) {
  if (v == null) return null;
  final t = '$v'.trim();
  return t.isEmpty ? null : t;
}

double? _d(Object? v) {
  if (v is num) return v.toDouble();
  final t = _s(v);
  return t == null ? null : double.tryParse(t);
}

/// 0 이하는 없는 값으로 본다 — 가격 · 시가총액 같은 "양수여야 뜻이 있는" 칸.
double? _pos(Object? v) {
  final d = _d(v);
  return (d == null || d <= 0) ? null : d;
}

List<Map<String, dynamic>> _maps(Object? raw) => [
  for (final e in (raw as List?) ?? const [])
    if (e is Map<String, dynamic>) e,
];

// ---- 시세 · 환율 -----------------------------------------------------------------

/// 현재가 한 종목 — `GET /securities/prices`(`PriceQuote`). 자산 평가와 증권 화면이 같이 쓴다.
class SecuritiesQuote {
  const SecuritiesQuote({
    required this.symbol,
    required this.price,
    required this.currency,
    this.previousClose,
    this.marketCode,
    this.exchangeCode,
    this.marketState,
    this.asOf,
    this.stale = false,
  });

  final String symbol;
  final double price;
  final String currency;

  /// 전일 종가. 못 구하면 null — 등락 표시에만 쓰이고 평가액에는 영향이 없다. 토스도 서버가 일봉으로 채운다.
  final double? previousClose;

  /// stock_master 시장코드(`KOSPI` · `US` …). 마스터에 없는 종목이면 null.
  final String? marketCode;

  /// stock_master 거래소 — 미국은 `NASDAQ` · `NYSE` …, 그 밖은 [marketCode] 와 같은 값. 모르면 null.
  final String? exchangeCode;

  /// 장 상태(`REGULAR` · `PRE` …). 증권사가 안 주면 null.
  final String? marketState;

  /// 서버가 이 값을 상류에서 받은 시각(오프셋 ISO-8601).
  final String? asOf;

  /// 새로 못 받아 지난 값을 낸 것인가.
  final bool stale;

  factory SecuritiesQuote.fromJson(Map<String, dynamic> j) => SecuritiesQuote(
    symbol: _s(j['symbol']) ?? '',
    price: _d(j['price']) ?? 0,
    currency: _s(j['currency']) ?? 'KRW',
    previousClose: _d(j['previousClose']),
    marketCode: _s(j['marketCode']),
    exchangeCode: _s(j['exchangeCode']),
    marketState: _s(j['marketState']),
    asOf: _s(j['asOf']),
    stale: j['stale'] == true,
  );
}

// ---- 캔들 ---------------------------------------------------------------------

/// 캔들 한 봉 — `SecuritiesCandle`. 금액은 표시용 문자열(증권사마다 소수 자릿수가 달라 숫자로 바꾸면 뒤 0 이 잘린다).
class SecuritiesCandle {
  const SecuritiesCandle({
    required this.timestamp,
    required this.openPrice,
    required this.highPrice,
    required this.lowPrice,
    required this.closePrice,
    required this.volume,
  });

  /// 오프셋이 붙은 ISO-8601 — 거래소 현지 시각.
  final String timestamp;
  final String openPrice;
  final String highPrice;
  final String lowPrice;
  final String closePrice;
  final String volume;

  factory SecuritiesCandle.fromJson(Map<String, dynamic> j) => SecuritiesCandle(
    timestamp: _s(j['timestamp']) ?? '',
    openPrice: _s(j['openPrice']) ?? '0',
    highPrice: _s(j['highPrice']) ?? '0',
    lowPrice: _s(j['lowPrice']) ?? '0',
    closePrice: _s(j['closePrice']) ?? '0',
    volume: _s(j['volume']) ?? '0',
  );

  double get closeValue => double.tryParse(closePrice) ?? 0;
  double get volumeValue => double.tryParse(volume) ?? 0;
}

/// 캔들 한 페이지 — groo-core `CursorResponse<SecuritiesCandle>`(content · meta.nextCursor).
class SecuritiesCandlePage {
  const SecuritiesCandlePage({required this.candles, this.nextCursor});

  final List<SecuritiesCandle> candles;

  /// 더 과거 페이지 커서. null 이면 끝.
  final String? nextCursor;

  factory SecuritiesCandlePage.fromJson(Map<String, dynamic> j) {
    final meta = j['meta'];
    return SecuritiesCandlePage(
      candles: _maps(j['content']).map(SecuritiesCandle.fromJson).toList(),
      nextCursor: meta is Map ? _s(meta['nextCursor']) : null,
    );
  }
}

// ---- 종목 상세 · 호가 · 체결 · 투자자 ---------------------------------------------------

/// 호가 한 칸.
class SecuritiesOrderbookLevel {
  const SecuritiesOrderbookLevel({required this.price, required this.volume});

  final String price;
  final String volume;

  double get priceValue => double.tryParse(price) ?? 0;
  double get volumeValue => double.tryParse(volume) ?? 0;
}

/// 호가 — `GET /securities/orderbook` · 상세 묶음의 `orderbook`.
class SecuritiesOrderbook {
  const SecuritiesOrderbook({
    required this.asks,
    required this.bids,
    this.currency,
  });

  final List<SecuritiesOrderbookLevel> asks;
  final List<SecuritiesOrderbookLevel> bids;
  final String? currency;

  /// 빈 호가(두 쪽 다 비었으면)는 null — 화면이 "호가 없음" 으로 읽는다.
  static SecuritiesOrderbook? fromJsonOrNull(Object? raw) {
    if (raw is! Map) return null;
    List<SecuritiesOrderbookLevel> side(Object? v) => [
      for (final e in (v as List?) ?? const [])
        if (e is Map && _s(e['price']) != null)
          SecuritiesOrderbookLevel(
            price: _s(e['price'])!,
            volume: _s(e['volume']) ?? '0',
          ),
    ];
    final asks = side(raw['asks']);
    final bids = side(raw['bids']);
    if (asks.isEmpty && bids.isEmpty) return null;
    return SecuritiesOrderbook(
      asks: asks,
      bids: bids,
      currency: _s(raw['currency']),
    );
  }
}

/// 종목 상세 시세 — `QuoteDetail`. 수치는 모두 null 허용(토스는 시가 · 고가 · 저가 · 거래량 · 이름을 주지 않는다).
class SecuritiesQuoteDetail {
  const SecuritiesQuoteDetail({
    this.symbol,
    this.marketCode,
    this.exchangeCode,
    this.name,
    this.currency,
    this.price,
    this.previousClose,
    this.open,
    this.high,
    this.low,
    this.volume,
    this.upperLimit,
    this.lowerLimit,
    this.marketState,
    this.asOf,
    this.stale = false,
  });

  final String? symbol;
  final String? marketCode;

  /// stock_master 거래소 — 미국은 `NASDAQ` · `NYSE` …, 그 밖은 [marketCode] 와 같은 값. 모르면 null.
  final String? exchangeCode;
  final String? name;
  final String? currency;
  final double? price;
  final double? previousClose;
  final double? open;
  final double? high;
  final double? low;
  final double? volume;
  final double? upperLimit;
  final double? lowerLimit;
  final String? marketState;
  final String? asOf;
  final bool stale;

  factory SecuritiesQuoteDetail.fromJson(Map<String, dynamic> j) =>
      SecuritiesQuoteDetail(
        symbol: _s(j['symbol']),
        marketCode: _s(j['marketCode']),
        exchangeCode: _s(j['exchangeCode']),
        name: _s(j['name']),
        currency: _s(j['currency']),
        price: _pos(j['price']),
        previousClose: _pos(j['previousClose']),
        open: _pos(j['open']),
        high: _pos(j['high']),
        low: _pos(j['low']),
        volume: _d(j['volume']),
        upperLimit: _pos(j['upperLimit']),
        lowerLimit: _pos(j['lowerLimit']),
        marketState: _s(j['marketState']),
        asOf: _s(j['asOf']),
        stale: j['stale'] == true,
      );
}

/// 상세 + 호가 — `GET /securities/quote`(`QuoteBundle`). 같은 응답에 호가가 없는 증권사(토스)면 [orderbook] 은 null.
class SecuritiesQuoteBundle {
  const SecuritiesQuoteBundle({required this.quote, this.orderbook});

  final SecuritiesQuoteDetail quote;
  final SecuritiesOrderbook? orderbook;

  factory SecuritiesQuoteBundle.fromJson(Map<String, dynamic> j) {
    final q = j['quote'];
    return SecuritiesQuoteBundle(
      quote: SecuritiesQuoteDetail.fromJson(
        q is Map<String, dynamic> ? q : const {},
      ),
      orderbook: SecuritiesOrderbook.fromJsonOrNull(j['orderbook']),
    );
  }
}

/// 최근 체결 한 건 — `SecuritiesTrade`. 최신이 먼저 온다.
class SecuritiesTrade {
  const SecuritiesTrade({
    required this.price,
    required this.volume,
    required this.timestamp,
  });

  final String price;
  final String volume;
  final String timestamp;

  double get priceValue => double.tryParse(price) ?? 0;
  double get volumeValue => double.tryParse(volume) ?? 0;

  static List<SecuritiesTrade> listFromJson(Object? raw) => [
    for (final e in (raw as List?) ?? const [])
      if (e is Map && _s(e['price']) != null)
        SecuritiesTrade(
          price: _s(e['price'])!,
          volume: _s(e['volume']) ?? '0',
          timestamp: _s(e['timestamp']) ?? '',
        ),
  ];
}

/// 투자자별 매매동향 하루 — 순매수 **주**, 개인이 null 일 수 있다(토스 당일 잠정).
class InvestorTradingDay {
  const InvestorTradingDay({
    required this.date,
    this.individual,
    this.foreigner,
    this.institution,
  });

  final String date;
  final double? individual;
  final double? foreigner;
  final double? institution;

  factory InvestorTradingDay.fromJson(Map<String, dynamic> j) =>
      InvestorTradingDay(
        date: _s(j['date']) ?? '',
        individual: _d(j['individual']),
        foreigner: _d(j['foreigner']),
        institution: _d(j['institution']),
      );

  static List<InvestorTradingDay> listFromJson(Object? raw) =>
      _maps(raw).map(InvestorTradingDay.fromJson).toList();
}

// ---- 장 상태 · 종목 정보 ----------------------------------------------------------

/// 장 상태를 묻는 시장 — 서버 `MarketRegion`.
enum SecuritiesMarket { kr, us }

/// 한 시장의 지금 장 상태 — `GET /securities/market-status`(`MarketStatus`).
///
/// 토스는 서버가 장 일정과 지금 시각으로 상태를 계산하고 세션 칸([date] · [regularOpen] · [regularClose])도 채운다.
/// 나무는 상태만 채운다.
class SecuritiesMarketStatus {
  const SecuritiesMarketStatus({
    this.state,
    this.date,
    this.regularOpen,
    this.regularClose,
    this.nextBusinessDay,
    this.asOf,
  });

  /// 장 상태(`REGULAR` · `PRE` · `AFTER` · `DAYTIME` · `SINGLE_PRICE` · `HALTED` · `BEFORE_OPEN` · `CLOSED`). 모르면 null.
  final String? state;

  /// 상태를 정한 거래일(`yyyy-MM-dd`). 모르면 null.
  final String? date;

  /// 그 거래일 정규장 시작 · 끝(오프셋 ISO-8601). 휴장이거나 모르면 null.
  final String? regularOpen;
  final String? regularClose;
  final String? nextBusinessDay;
  final String? asOf;

  factory SecuritiesMarketStatus.fromJson(Map<String, dynamic> j) =>
      SecuritiesMarketStatus(
        state: _s(j['state']),
        date: _s(j['date']),
        regularOpen: _s(j['regularOpen']),
        regularClose: _s(j['regularClose']),
        nextBusinessDay: _s(j['nextBusinessDay']),
        asOf: _s(j['asOf']),
      );
}

/// 투자 경고 이름표 하나 — `InstrumentWarning`.
class SecuritiesInstrumentWarning {
  const SecuritiesInstrumentWarning({required this.warningType});

  /// 경고 어휘(토스 `StockWarning.warningType` 그대로 — 나무도 서버가 이 어휘로 옮긴다).
  final String warningType;
}

/// 종목 기본 정보 — `GET /securities/instruments`(`InstrumentInfo`). 서버가 6시간 기억한다.
class SecuritiesInstrument {
  const SecuritiesInstrument({
    required this.symbol,
    this.marketCode,
    this.exchangeCode,
    this.name,
    this.securityType,
    this.currency,
    this.sector,
    this.listingDate,
    this.sharesOutstanding,
    this.marketCap,
    this.tradingSuspended,
    this.warnings = const [],
  });

  final String symbol;

  /// stock_master 시장코드(`KOSPI` · `US` …).
  final String? marketCode;

  /// stock_master 거래소 — 미국은 `NASDAQ` · `NYSE` …, 그 밖은 [marketCode] 와 같은 값. 모르면 null.
  final String? exchangeCode;
  final String? name;

  /// 증권사 원문 유형(`ETF` …).
  final String? securityType;
  final String? currency;
  final String? sector;
  final String? listingDate;

  /// 상장(발행) 주식 수.
  final double? sharesOutstanding;

  /// 시가총액 — 거래 통화 기준.
  final double? marketCap;

  /// 거래정지 여부. 국내 종목만 값이 있고, 모르면(미국 등) null — 화면이 "거래상태" 줄을 그리지 않는다.
  final bool? tradingSuspended;
  final List<SecuritiesInstrumentWarning> warnings;

  bool get isEtf => securityType?.toUpperCase() == 'ETF';

  factory SecuritiesInstrument.fromJson(Map<String, dynamic> j) {
    final suspended = j['tradingSuspended'];
    return SecuritiesInstrument(
      symbol: _s(j['symbol']) ?? '',
      marketCode: _s(j['marketCode']),
      exchangeCode: _s(j['exchangeCode']),
      name: _s(j['name']),
      securityType: _s(j['securityType']),
      currency: _s(j['currency']),
      sector: _s(j['sector']),
      listingDate: _s(j['listingDate']),
      sharesOutstanding: _pos(j['sharesOutstanding']),
      marketCap: _pos(j['marketCap']),
      tradingSuspended: suspended is bool ? suspended : null,
      warnings: [
        for (final w in _maps(j['warnings']))
          if (_s(w['warningType']) != null)
            SecuritiesInstrumentWarning(warningType: _s(w['warningType'])!),
      ],
    );
  }
}

// ---- 보유 · 예수금 -----------------------------------------------------------------

/// 보유 한 종목 — `Holding`. 금액은 **그 종목의 거래 통화** 기준, 수익률은 %.
class SecuritiesHolding {
  const SecuritiesHolding({
    required this.symbol,
    required this.name,
    required this.currency,
    required this.quantity,
    this.marketCode,
    this.sellableQuantity,
    this.avgPrice,
    this.currentPrice,
    this.purchaseAmount,
    this.evalAmount,
    this.profitLoss,
    this.profitRate,
    this.dailyProfitLoss,
    this.dailyProfitRate,
    this.commission,
    this.tax,
  });

  final String symbol;
  final String name;
  final String currency;
  final double quantity;
  final String? marketCode;

  /// 매도 가능 수량 — 주는 증권사(나무 해외)만. 없으면 null.
  final double? sellableQuantity;
  final double? avgPrice;
  final double? currentPrice;
  final double? purchaseAmount;
  final double? evalAmount;
  final double? profitLoss;

  /// 수익률(%).
  final double? profitRate;
  final double? dailyProfitLoss;

  /// 일간 수익률(%).
  final double? dailyProfitRate;

  /// 수수료 · 세금 — 주는 증권사만. 없으면 null.
  final double? commission;
  final double? tax;

  /// 화면에 보이는 이름 — 이름이 비면 코드.
  String get displayName => name.isNotEmpty ? name : symbol;

  /// 목록 줄 키 — 같은 코드가 두 통화에 있어도 겹치지 않는다.
  String get key => '$currency:$symbol';

  factory SecuritiesHolding.fromJson(Map<String, dynamic> j) =>
      SecuritiesHolding(
        symbol: _s(j['symbol']) ?? '',
        name: _s(j['name']) ?? '',
        currency: (_s(j['currency']) ?? 'KRW').toUpperCase(),
        quantity: _d(j['quantity']) ?? 0,
        marketCode: _s(j['marketCode']),
        sellableQuantity: _d(j['sellableQuantity']),
        avgPrice: _d(j['avgPrice']),
        currentPrice: _d(j['currentPrice']),
        purchaseAmount: _d(j['purchaseAmount']),
        evalAmount: _d(j['evalAmount']),
        profitLoss: _d(j['profitLoss']),
        profitRate: _d(j['profitRate']),
        dailyProfitLoss: _d(j['dailyProfitLoss']),
        dailyProfitRate: _d(j['dailyProfitRate']),
        commission: _d(j['commission']),
        tax: _d(j['tax']),
      );
}

/// 통화 하나의 보유 요약 — `HoldingSummary`. 수익률은 %.
class SecuritiesHoldingSummary {
  const SecuritiesHoldingSummary({
    required this.currency,
    required this.count,
    this.purchaseAmount,
    this.evalAmount,
    this.profitLoss,
    this.profitRate,
    this.dailyProfitLoss,
    this.dailyProfitRate,
  });

  final String currency;
  final int count;
  final double? purchaseAmount;
  final double? evalAmount;
  final double? profitLoss;
  final double? profitRate;
  final double? dailyProfitLoss;
  final double? dailyProfitRate;

  factory SecuritiesHoldingSummary.fromJson(Map<String, dynamic> j) =>
      SecuritiesHoldingSummary(
        currency: (_s(j['currency']) ?? 'KRW').toUpperCase(),
        count: (j['count'] as num?)?.toInt() ?? 0,
        purchaseAmount: _d(j['purchaseAmount']),
        evalAmount: _d(j['evalAmount']),
        profitLoss: _d(j['profitLoss']),
        profitRate: _d(j['profitRate']),
        dailyProfitLoss: _d(j['dailyProfitLoss']),
        dailyProfitRate: _d(j['dailyProfitRate']),
      );
}

/// 계좌 보유 전체 — `GET /securities/holdings`(`HoldingsOverview`). 나무 원화 · 달러 잔고도 서버가 합친다.
class SecuritiesHoldings {
  const SecuritiesHoldings({
    required this.items,
    required this.byCurrency,
    this.totalKrw,
    this.accountId,
    this.asOf,
  });

  final List<SecuritiesHolding> items;

  /// 통화별 요약.
  final List<SecuritiesHoldingSummary> byCurrency;

  /// 원화 환산 합계 — 환율을 하나라도 못 구했으면 null(부분합으로 금액을 왜곡하지 않는다).
  final SecuritiesHoldingSummary? totalKrw;
  final String? accountId;

  /// 서버가 상류에서 받은 시각(오프셋 ISO-8601) — "받은 지 얼마나 됐나" 를 이 값으로 잰다.
  final String? asOf;

  SecuritiesHoldingSummary? summaryOf(String currency) =>
      byCurrency.where((s) => s.currency == currency).firstOrNull;

  factory SecuritiesHoldings.fromJson(Map<String, dynamic> j) {
    final total = j['totalKrw'];
    return SecuritiesHoldings(
      items: _maps(j['items']).map(SecuritiesHolding.fromJson).toList(),
      byCurrency: _maps(
        j['byCurrency'],
      ).map(SecuritiesHoldingSummary.fromJson).toList(),
      totalKrw: total is Map<String, dynamic>
          ? SecuritiesHoldingSummary.fromJson(total)
          : null,
      accountId: _s(j['accountId']),
      asOf: _s(j['asOf']),
    );
  }
}

/// 예수금 — `GET /securities/cash`(`CashBalance`). 증권사가 주지 않는 칸은 null(토스는 [orderable] 만, 나무 달러는
/// [orderable] 이 없다).
class SecuritiesCash {
  const SecuritiesCash({
    required this.currency,
    this.deposit,
    this.orderable,
    this.asOf,
  });

  final String currency;
  final double? deposit;
  final double? orderable;
  final String? asOf;

  factory SecuritiesCash.fromJson(Map<String, dynamic> j) => SecuritiesCash(
    currency: (_s(j['currency']) ?? '').toUpperCase(),
    deposit: _d(j['deposit']),
    orderable: _d(j['orderable']),
    asOf: _s(j['asOf']),
  );
}

/// 서버가 준 시각(`asOf`)에서 [now] 까지 [maxAge] 가 지났나 — 받은 적이 없거나 읽을 수 없으면 지난 것으로 본다.
bool securitiesAsOfStale(String? asOf, DateTime now, Duration maxAge) {
  final at = asOf == null ? null : DateTime.tryParse(asOf);
  return at == null || now.difference(at) >= maxAge;
}
