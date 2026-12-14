/// 증권 조회 repository — 백엔드 증권사 무관 공통 경로 `/api/v1/securities/**`.
/// Dio baseUrl 이 이미 `/api/v1` 이므로 경로는 `/securities/...`.
///
/// 토스 · 나무 탭과 가계부 자산이 **같은 경로 · 같은 모양**을 쓴다. 탭은 [SecuritiesBroker] 를 넘겨 그 증권사로만 부르고,
/// 자산(증권사를 모른다)은 넘기지 않아 서버가 고른다(기본 증권사 → 그 기능을 주는 다른 연결 증권사).
///
/// - broker 선택: 시세 · 환율 · 캔들 · 상세 · 호가 · 체결 · 투자자 · 장 상태 · 종목 정보
/// - broker 필수: 보유 · 예수금 — 계좌는 증권사마다 따로라 기본 증권사로 고를 수 없다
///
/// 증권사가 그 기능을 주지 않으면 409 `SEC_013` — [isSecuritiesUnsupported] 로 가려 그 부분만 숨긴다.
library;

import 'package:dio/dio.dart';

import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';

/// 증권사가 그 기능을 지원하지 않는다(409 `SEC_013`) — 화면은 실패가 아니라 그 부분을 숨긴다.
bool isSecuritiesUnsupported(Object? error) =>
    error is ApiException && error.code == 'SEC_013';

class SecuritiesRepository {
  SecuritiesRepository(this._dio);
  final Dio _dio;

  dynamic _payload(Response<dynamic> res) {
    final body = res.data;
    if (body is Map<String, dynamic>) return body['data'];
    return body;
  }

  Future<dynamic> _get(String path, Map<String, dynamic> query) async {
    try {
      final res = await _dio.get<dynamic>(path, queryParameters: query);
      return _payload(res);
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  Map<String, dynamic> _map(Object? p) =>
      p is Map<String, dynamic> ? p : const {};

  // ---- broker 선택 ---------------------------------------------------------------

  /// 현재가 — 못 구한 종목은 결과에서 빠진다. 심볼이 없으면 부르지 않는다(서버 상한 50).
  Future<List<SecuritiesQuote>> getPrices(
    List<String> symbols, {
    SecuritiesBroker? broker,
  }) async {
    if (symbols.isEmpty) return const [];
    final p = await _get('/securities/prices', {
      'symbols': symbols.join(','),
      'broker': ?broker?.code,
    });
    if (p is! List) return const [];
    return p
        .whereType<Map<String, dynamic>>()
        .map(SecuritiesQuote.fromJson)
        .toList();
  }

  /// [base] → [quote] 환율. 못 구하면 null.
  Future<double?> getExchangeRate({
    String base = 'USD',
    String quote = 'KRW',
    SecuritiesBroker? broker,
  }) async {
    final p = await _get('/securities/exchange-rate', {
      'base': base,
      'quote': quote,
      'broker': ?broker?.code,
    });
    final rate = _map(p)['rate'];
    return rate is num ? rate.toDouble() : double.tryParse('${rate ?? ''}');
  }

  /// 캔들 한 페이지 — [interval] `1m` · `1d` · `1w`. [size] 는 서버 상한(200)을 넘기지 않는다.
  Future<SecuritiesCandlePage> getCandles(
    String symbol,
    String interval, {
    int? size,
    SecuritiesBroker? broker,
  }) async {
    final p = await _get('/securities/candles', {
      'symbol': symbol,
      'interval': interval,
      'size': ?size,
      'broker': ?broker?.code,
    });
    return SecuritiesCandlePage.fromJson(_map(p));
  }

  /// 종목 상세 시세 + 호가(같은 응답에 오는 증권사면).
  Future<SecuritiesQuoteBundle> getQuote(
    String symbol, {
    SecuritiesBroker? broker,
  }) async {
    final p = await _get('/securities/quote', {
      'symbol': symbol,
      'broker': ?broker?.code,
    });
    return SecuritiesQuoteBundle.fromJson(_map(p));
  }

  /// 호가. 상류가 비워 보내면 null.
  Future<SecuritiesOrderbook?> getOrderbook(
    String symbol, {
    SecuritiesBroker? broker,
  }) async {
    final p = await _get('/securities/orderbook', {
      'symbol': symbol,
      'broker': ?broker?.code,
    });
    return SecuritiesOrderbook.fromJsonOrNull(p);
  }

  /// 최근 체결, 최신이 먼저.
  Future<List<SecuritiesTrade>> getTrades(
    String symbol, {
    int count = 20,
    SecuritiesBroker? broker,
  }) async {
    final p = await _get('/securities/trades', {
      'symbol': symbol,
      'count': count,
      'broker': ?broker?.code,
    });
    return SecuritiesTrade.listFromJson(p);
  }

  /// 투자자별 매매동향(국내 종목만 — 해외는 빈 목록). 최신이 먼저, 순매수 주.
  Future<List<InvestorTradingDay>> getInvestorTrading(
    String symbol, {
    int count = 5,
    SecuritiesBroker? broker,
  }) async {
    final p = await _get('/securities/investor-trading', {
      'symbol': symbol,
      'count': count,
      'broker': ?broker?.code,
    });
    return InvestorTradingDay.listFromJson(p);
  }

  /// 지금 장 상태.
  Future<SecuritiesMarketStatus> getMarketStatus(
    SecuritiesMarket market, {
    SecuritiesBroker? broker,
  }) async {
    final p = await _get('/securities/market-status', {
      'market': market.name.toUpperCase(),
      'broker': ?broker?.code,
    });
    return SecuritiesMarketStatus.fromJson(_map(p));
  }

  /// 종목 기본 정보 — 못 받은 종목은 빠진다.
  Future<List<SecuritiesInstrument>> getInstruments(
    List<String> symbols, {
    SecuritiesBroker? broker,
  }) async {
    if (symbols.isEmpty) return const [];
    final p = await _get('/securities/instruments', {
      'symbols': symbols.join(','),
      'broker': ?broker?.code,
    });
    if (p is! List) return const [];
    return p
        .whereType<Map<String, dynamic>>()
        .map(SecuritiesInstrument.fromJson)
        .toList();
  }

  // ---- broker 필수(계좌) — 계좌를 안 주면 서버가 첫 사용 가능 계좌를 쓴다 ------------------

  /// 보유 전체 + 통화별 요약 + 원화 환산 합계.
  Future<SecuritiesHoldings> getHoldings(SecuritiesBroker broker) async {
    final p = await _get('/securities/holdings', {'broker': broker.code});
    return SecuritiesHoldings.fromJson(_map(p));
  }

  /// 예수금 — [currency] `KRW` · `USD`.
  Future<SecuritiesCash> getCash(
    SecuritiesBroker broker, {
    required String currency,
  }) async {
    final p = await _get('/securities/cash', {
      'broker': broker.code,
      'currency': currency,
    });
    final cash = SecuritiesCash.fromJson(_map(p));
    return cash.currency.isEmpty
        ? SecuritiesCash(currency: currency, asOf: cash.asOf)
        : cash;
  }
}
