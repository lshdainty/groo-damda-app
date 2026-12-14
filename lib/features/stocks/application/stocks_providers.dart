/// 증권 화면의 증권사 무관 조회가 아닌 providers — 종목 마스터 검색 · 관심목록 · 토스에만 있는 랭킹 · 시장 지표.
/// 시세 · 보유 · 상세 같은 증권 조회는 `securities_providers.dart`(공통 경로 `/securities/**`)에 있다.
/// 화면이 실패 한 벌로 보여 주는 provider 는 오류를 던지고, 보조 값(지수 추이선 · 종목명)만 에러를 삼키고 빈 값으로 폴백한다.
library;

import 'package:groo_damda_app/core/format/stock_name.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:groo_damda_app/features/stocks/application/securities_retry.dart';

import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/features/stocks/data/stocks_repository.dart';
import 'package:groo_damda_app/features/stocks/data/toss_dto.dart';
import 'package:groo_damda_app/features/stocks/data/watch_dto.dart';

final stocksRepositoryProvider = FutureProvider<StocksRepository>((ref) async {
  final dio = await ref.watch(dioProvider.future);
  return StocksRepository(dio);
});

/// 등락률(%) = (현재가 − 전일종가) / 전일종가. 어느 한쪽이 없으면 null.
double? changePctOf(double? lastPrice, double? prevClose) {
  if (lastPrice == null || prevClose == null || prevClose <= 0) return null;
  return (lastPrice - prevClose) / prevClose * 100;
}

/// 주식 랭킹 (발견 탭). 키 = "type|marketCountry|duration". 오류는 던진다("순위를 불러오지 못했어요").
final tossRankingsProvider = FutureProvider.family<TossRankingResponse, String>(
  (ref, key) async {
    final parts = key.split('|');
    final repo = await ref.watch(stocksRepositoryProvider.future);
    return repo.getRankings(
      type: parts[0],
      marketCountry: parts[1],
      duration: parts[2],
    );
  },
  retry: securitiesNoRetry,
);

/// 국내 지수 현재가 (KOSPI·KOSDAQ). 오류는 던진다 — 시장 띠가 "시장 정보를 불러오지 못했어요" 를 보인다.
final tossIndicatorPricesProvider = FutureProvider<List<TossIndicatorPrice>>((
  ref,
) async {
  final repo = await ref.watch(stocksRepositoryProvider.future);
  return repo.getIndicatorPrices(const ['KOSPI', 'KOSDAQ']);
}, retry: securitiesNoRetry);

/// 관심목록 (서버 stock-watch). 오류는 던진다 — 화면이 "관심 종목을 불러오지 못했어요" 로 보인다.
final watchGroupsProvider = FutureProvider<List<StockWatchGroup>>((ref) async {
  final repo = await ref.watch(stocksRepositoryProvider.future);
  return repo.getWatchGroups();
});

/// 지수 추이선 종가 — 실패해도 화면은 멀쩡하다(추이선만 빠진다).
final tossIndicatorClosesProvider = FutureProvider.family<List<double>, String>(
  (ref, symbol) async {
    try {
      final repo = await ref.watch(stocksRepositoryProvider.future);
      return await repo.getIndicatorCloses(symbol);
    } catch (_) {
      return const [];
    }
  },
  retry: securitiesNoRetry,
);

/// 종목 마스터 검색 (서버 stock_master — 국내 + 해외 6개국). 오류는 던진다 — 받지 못한 것은 0건이 아니다.
///
/// 검색 시트 둘(자산의 종목 추가 · 증권의 종목 찾기)은 실패를 실패 갈래 + [다시 시도]로 보인다(searchable-list.md
/// 실패). 종목 상세는 시장 · 통화를 읽는다 — 나무는 실패면 실패 한 벌, 토스는 `.value` 만 본다
/// (못 받으면 시세 · 보유의 통화로 메운다).
///
/// autoDispose 다 — 시트를 닫으면 받은 값 · 실패를 버린다. 오프라인 때 받은 실패가 남아 망을 되살린 뒤 다시 열어도
/// 요청 없이 실패가 바로 뜨던 것을 막는다(데이터 신선도: 화면이 안 볼 때는 들고 있지 않는다 — keep_alive_refresh 대상 아님).
final stockSearchProvider = FutureProvider.autoDispose
    .family<List<StockMasterItem>, String>((ref, query) async {
      final q = query.trim();
      if (q.isEmpty) return const [];
      final repo = await ref.watch(stocksRepositoryProvider.future);
      return repo.searchStocks(q);
    });

/// 금 추가 시트의 금현물 상품 두 개(KRX 금시장). 오류는 던진다 — 시트가 실패 + [다시 시도]를 보인다.
///
/// autoDispose 다 — 시트를 닫으면 버린다(종목 검색과 같은 까닭, keep_alive_refresh 대상 아님).
final goldProductsProvider = FutureProvider.autoDispose<List<StockMasterItem>>((
  ref,
) async {
  final repo = await ref.watch(stocksRepositoryProvider.future);
  return repo.goldProducts();
});

/// 심볼 → 종목명(앱 언어 순서 — [pickStockName]) (연결된 종목 표시용). 심볼 정확 일치만 취하고 없으면 null.
/// 국내 005930 과 상해 600519 처럼 시장 간 심볼이 겹칠 수 있어 토스 시세 대상(KR/US)을 우선한다.
final stockSymbolNameProvider = FutureProvider.family<String?, String>((
  ref,
  symbol,
) async {
  final sym = symbol.trim();
  if (sym.isEmpty) return null;
  try {
    final repo = await ref.watch(stocksRepositoryProvider.future);
    final items = await repo.searchStocks(sym, size: 20);
    final exact = items
        .where((s) => s.symbol.toUpperCase() == sym.toUpperCase())
        .toList();
    if (exact.isEmpty) return null;
    final pick = exact.firstWhere(
      (s) => s.countryCode == 'KR' || s.countryCode == 'US',
      orElse: () => exact.first,
    );
    return pickStockName(
      nameKr: pick.nameKr,
      nameEn: pick.nameEn,
      symbol: pick.symbol,
    );
  } catch (_) {
    return null;
  }
});
