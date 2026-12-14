/// 증권 조회 providers — 증권사 무관 공통 경로(`/securities/**`) 하나로 토스 · 나무 탭과 가계부 자산이 같이 쓴다.
///
/// 탭은 키에 [SecuritiesBroker] 를 넣어 그 증권사로만 부른다. 자산 화면처럼 증권사를 모르는 자리는 broker 를 비워
/// 서버가 고르게 한다([securitiesPricesProvider] 의 `broker: null`).
///
/// ## 오류
/// 화면이 실패 한 벌로 보이는 조회는 오류를 던진다. 증권사가 그 기능을 주지 않으면(409 `SEC_013`) 화면이
/// [isSecuritiesUnsupported] 로 가려 그 부분만 숨긴다.
///
/// ## 언제 다시 받나
/// 시세 · 보유 · 호가 · 체결 · 장 상태 · 예수금 · 환율 · 캔들은 **증권 화면이 자기 박자로** 다시 받는다(타이머 · 앱 복귀 ·
/// 진입 때 [securitiesAsOfStale]). 그래서 `keep_alive_refresh` 의 60초 규칙에 올리지 않는다 — 자산 화면의 10초 평가와
/// 같은 이유다(거기에 적어 두었다). 주기 없이 한 번 읽는 [securitiesInstrumentProvider] 만 앱 복귀 때 비운다
/// (`invalidateKeepAliveProviders`).
///
/// ## 나무 박자 — 웹과 같다
///
/// 나무엔 다건 조회 API 가 없어 조회 한 번이 곧 상류 1콜이고, 유량 제한(429)이 있다. 그래서 박자를 앱에서 새로 정하지
/// 않고 웹(`NamuStocksPage` · `useNamu`)을 그대로 따른다.
///
/// | | 웹 | 앱 |
/// |---|---|---|
/// | 관심 시세 | 30초 폴링, 탭이 가려지면 멈춤 | [namuPricePollInterval] |
/// | 상세 시세(머리 · 오늘 시세 · 호가) | 10초, 상세가 보일 때만 | [namuDetailPollInterval] |
/// | 체결 | 5초, 체결 탭이 골라져 있고 화면이 보일 때만 | [namuTradesPollInterval] |
/// | 투자자별 | 상세를 열 때 한 번 · 5분 | 폴링 없음 |
/// | 장 상태(시장 띠) | 60초, 시장마다 대표 종목 하나 | [namuMarketStatePollInterval] |
/// | 예수금 | 폴링 없음. 진입 · 창 복귀 때 60초 지났으면 | [namuCashStaleTime] |
/// | 보유 종목 | 폴링 없음. 진입 · 창 복귀 때 30초 지났으면(`staleTime`) | [namuHoldingsStaleTime] |
/// | 실패한 조회 | 다시 안 친다(`retry: false`) | [securitiesNoRetry] |
///
/// 서버가 시세 · 상세를 사용자 × 종목 20초 캐시로 쥐므로 상류는 20초에 한 번이다.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/features/stocks/application/securities_retry.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';
import 'package:groo_damda_app/features/stocks/data/securities_repository.dart';

/// 나무 관심 시세를 다시 받는 주기.
const namuPricePollInterval = Duration(seconds: 30);

/// 환율을 다시 받는 박자 — [namuPricePollInterval] 마다 한 칸, 20칸 = 10분(웹 나무 환율 10분).
const kNamuFxRefreshTicks = 20;

/// 일별 시세(일봉)를 다시 받는 박자 — 10칸 = 5분(웹 staleTime 5분).
const kNamuDailyRefreshTicks = 10;

/// 나무 종목 상세 시세(머리 · 오늘 시세 · 호가)를 다시 받는 주기 — 상세가 보일 때만.
const namuDetailPollInterval = Duration(seconds: 10);

/// 나무 체결을 다시 받는 주기 — 체결 탭이 골라져 있고 화면이 보일 때만(서버 캐시 없음).
const namuTradesPollInterval = Duration(seconds: 5);

/// 시장 띠의 장 상태를 다시 받는 주기.
const namuMarketStatePollInterval = Duration(seconds: 60);

/// 나무 예수금이 낡았다고 보는 시간.
const namuCashStaleTime = Duration(seconds: 60);

/// 나무 보유 종목이 낡았다고 보는 시간.
const namuHoldingsStaleTime = Duration(seconds: 30);

final securitiesRepositoryProvider = FutureProvider<SecuritiesRepository>((
  ref,
) async {
  final dio = await ref.watch(dioProvider.future);
  return SecuritiesRepository(dio);
});

/// 증권사 + 콤마로 이은 심볼(겹침을 빼고 정렬, 50 씩). broker 가 null 이면 서버가 고른다(가계부 자산).
typedef SecuritiesPricesKey = ({SecuritiesBroker? broker, String symbols});

/// 증권사 + 종목 하나.
typedef SecuritiesSymbolKey = ({SecuritiesBroker broker, String symbol});

/// 현재가 — 전일 종가 · 장 상태가 딸려 온다(토스 전일 종가도 서버가 채운다). 실패는 던진다 — 호출부가 받던 값을 남긴다.
final securitiesPricesProvider =
    FutureProvider.family<List<SecuritiesQuote>, SecuritiesPricesKey>((
      ref,
      key,
    ) async {
      if (key.symbols.isEmpty) return const [];
      final repo = await ref.watch(securitiesRepositoryProvider.future);
      return repo.getPrices(key.symbols.split(','), broker: key.broker);
    }, retry: securitiesNoRetry);

/// USD→KRW 환율 — 그 증권사 경로. 못 구하면 null.
final securitiesExchangeRateProvider =
    FutureProvider.family<double?, SecuritiesBroker>((ref, broker) async {
      final repo = await ref.watch(securitiesRepositoryProvider.future);
      return repo.getExchangeRate(broker: broker);
    }, retry: securitiesNoRetry);

/// 일봉 최근 열 봉 — 오늘 시세(오늘 봉)와 일별 시세가 같이 읽는다.
final securitiesDailyCandlesProvider =
    FutureProvider.family<SecuritiesCandlePage, SecuritiesSymbolKey>((
      ref,
      key,
    ) async {
      final repo = await ref.watch(securitiesRepositoryProvider.future);
      return repo.getCandles(key.symbol, '1d', size: 10, broker: key.broker);
    }, retry: securitiesNoRetry);

/// 종목 상세 시세 + 호가(같은 응답에 오는 증권사면). 실패는 던진다.
final securitiesQuoteProvider =
    FutureProvider.family<SecuritiesQuoteBundle, SecuritiesSymbolKey>((
      ref,
      key,
    ) async {
      final repo = await ref.watch(securitiesRepositoryProvider.future);
      return repo.getQuote(key.symbol, broker: key.broker);
    }, retry: securitiesNoRetry);

/// 호가 — 상세 응답에 호가가 없는 증권사(토스)가 따로 부른다. 비었으면 null.
final securitiesOrderbookProvider =
    FutureProvider.family<SecuritiesOrderbook?, SecuritiesSymbolKey>((
      ref,
      key,
    ) async {
      if (key.symbol.isEmpty) return null;
      final repo = await ref.watch(securitiesRepositoryProvider.future);
      return repo.getOrderbook(key.symbol, broker: key.broker);
    }, retry: securitiesNoRetry);

/// 최근 체결(최신이 먼저).
final securitiesTradesProvider =
    FutureProvider.family<List<SecuritiesTrade>, SecuritiesSymbolKey>((
      ref,
      key,
    ) async {
      if (key.symbol.isEmpty) return const [];
      final repo = await ref.watch(securitiesRepositoryProvider.future);
      return repo.getTrades(key.symbol, broker: key.broker);
    }, retry: securitiesNoRetry);

/// 투자자별 매매동향(국내 종목만). 5분 안에는 다시 안 받는다(화면이 같은 심볼을 다시 열어도).
final securitiesInvestorTradingProvider = FutureProvider.autoDispose
    .family<List<InvestorTradingDay>, SecuritiesSymbolKey>((ref, key) async {
      final link = ref.keepAlive();
      final timer = Timer(const Duration(minutes: 5), link.close);
      ref.onDispose(timer.cancel);
      final repo = await ref.watch(securitiesRepositoryProvider.future);
      return repo.getInvestorTrading(key.symbol, broker: key.broker);
    }, retry: securitiesNoRetry);

/// 증권사 + 시장.
typedef SecuritiesMarketKey = ({
  SecuritiesBroker broker,
  SecuritiesMarket market,
});

/// 지금 장 상태 — 토스는 서버가 장 일정으로 계산한다. 화면이 60초마다 다시 받는다.
final securitiesMarketStatusProvider =
    FutureProvider.family<SecuritiesMarketStatus, SecuritiesMarketKey>((
      ref,
      key,
    ) async {
      final repo = await ref.watch(securitiesRepositoryProvider.future);
      return repo.getMarketStatus(key.market, broker: key.broker);
    }, retry: securitiesNoRetry);

/// 종목 기본 정보(이름 · 시장 · 유형 · 상장일 · 주식 수 · 시가총액 · 거래정지 · 경고). 못 받은 종목이면 null.
/// 서버가 6시간 기억한다 — 주기로 다시 받지 않고 앱 복귀 때 비운다(`invalidateKeepAliveProviders`).
final securitiesInstrumentProvider =
    FutureProvider.family<SecuritiesInstrument?, SecuritiesSymbolKey>((
      ref,
      key,
    ) async {
      if (key.symbol.isEmpty) return null;
      final repo = await ref.watch(securitiesRepositoryProvider.future);
      final list = await repo.getInstruments([key.symbol], broker: key.broker);
      return list.firstOrNull;
    });

/// 보유 전체 — 통화별 요약과 원화 합계를 서버가 센다(나무 원화 · 달러 잔고도 서버가 합친다). 실패는 던진다.
/// "받은 지 얼마나 됐나" 는 응답의 `asOf` 로 잰다([securitiesAsOfStale]).
final securitiesHoldingsProvider =
    FutureProvider.family<SecuritiesHoldings, SecuritiesBroker>((
      ref,
      broker,
    ) async {
      final repo = await ref.watch(securitiesRepositoryProvider.future);
      return repo.getHoldings(broker);
    }, retry: securitiesNoRetry);

/// 증권사 + 통화(`KRW` · `USD`).
typedef SecuritiesCashKey = ({SecuritiesBroker broker, String currency});

/// 예수금 — 토스는 주문 가능 금액만, 나무 달러는 예수금만 온다. 실패는 던진다.
final securitiesCashProvider =
    FutureProvider.family<SecuritiesCash, SecuritiesCashKey>((ref, key) async {
      final repo = await ref.watch(securitiesRepositoryProvider.future);
      return repo.getCash(key.broker, currency: key.currency);
    }, retry: securitiesNoRetry);
